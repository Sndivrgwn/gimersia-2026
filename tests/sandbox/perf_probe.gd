extends Node2D

## Probe performa runtime (Fase 0).
##
## Menjalankan island.tscn yang sebenarnya (bukan simulasi) lalu mencatat
## frame interval, waktu process/physics, draw call, dan jumlah node.
## Skenario disiapkan lewat argumen pengguna:
##
##   godot --path . res://tests/sandbox/perf_probe.tscn -- \
##       --scenario=day|dusk|night --seconds=6 --vsync=default|on|off --tag=before
##
## `--fauna=none` membebaskan semua fauna setelah skenario disiapkan; dipakai
## untuk ablasi (mengukur berapa besar biaya populasi fauna).
##
## Ini alat ukur manual, bukan tes GUT: hasil dicetak sebagai satu baris
## `PERF_RESULT {json}` dan disimpan di `user://perf_<tag>_<scenario>_<vsync>.json`.
## Jalankan dengan binary console supaya stdout tertangkap.

const ISLAND_SCENE: PackedScene = preload("res://src/levels/island/island.tscn")
const BOAR_SCENE: PackedScene = preload("res://src/entities/fauna/wild_boar/wild_boar.tscn")

const BOAR_COUNT := 12
const DEFAULT_SECONDS := 6.0
const WARMUP_SECONDS := 2.0
## Beberapa frame pertama setelah warmup masih membawa tween intro/fade.
const DROP_SAMPLES := 5
const SCENARIOS: Array[String] = ["day", "dusk", "night"]

var _scenario: String = "day"
var _seconds: float = DEFAULT_SECONDS
var _vsync: String = "default"
var _tag: String = "run"
var _fauna_mode: String = "keep"

var _island: Node2D
var _clock: Node
var _player: Node2D
var _stats: StatsComponent

var _samples: Array[Dictionary] = []
var _last_usec: int = 0
var _warmup_left: float = 0.0
var _sample_left: float = 0.0
var _sampling: bool = false
var _finished: bool = false


func _ready() -> void:
	_parse_args()
	_apply_vsync()
	print(
		"PERF_START scenario=%s seconds=%.1f vsync=%s tag=%s"
		% [_scenario, _seconds, _vsync, _tag]
	)

	_island = ISLAND_SCENE.instantiate() as Node2D
	if _island == null:
		_fail("island.tscn tidak bisa diinstansiasi")
		return
	add_child(_island)

	await get_tree().process_frame
	await get_tree().process_frame

	_clock = get_node_or_null("/root/DayNightManager")
	_player = _island.get_node_or_null("Player") as Node2D
	if _clock == null or _player == null:
		_fail("DayNightManager atau Player tidak ditemukan")
		return
	_stats = _player.get_node_or_null("StatsComponent") as StatsComponent

	await _setup_scenario()
	if _fauna_mode == "none":
		await _free_fauna()
	await get_tree().process_frame

	_warmup_left = WARMUP_SECONDS
	_last_usec = Time.get_ticks_usec()


func _process(delta: float) -> void:
	if _finished:
		return

	var now := Time.get_ticks_usec()
	var frame_ms := float(now - _last_usec) / 1000.0
	_last_usec = now

	if _warmup_left > 0.0:
		_warmup_left -= delta
		return

	if not _sampling:
		_sampling = true
		_sample_left = _seconds
		_samples.clear()
		return

	_sample_left -= delta
	_samples.append({
		"frame_ms": frame_ms,
		"process_ms": float(Performance.get_monitor(Performance.TIME_PROCESS)) * 1000.0,
		"physics_ms": float(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)) * 1000.0,
		"draw_calls": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"primitives": int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
		"fps": Engine.get_frames_per_second(),
	})

	if _sample_left <= 0.0:
		_finished = true
		_finish()


# --- Skenario ---------------------------------------------------------------

func _setup_scenario() -> void:
	match _scenario:
		"night":
			await _setup_night()
		"dusk":
			_setup_dusk()
		_:
			_setup_day()


func _setup_day() -> void:
	# Hari 1 siang, jauh dari senja.
	_clock.restore_state(1, 0, 20.0)


func _setup_dusk() -> void:
	# Sisa 45 detik siang: sudah di dalam jendela transisi senja (60 detik).
	var day_length := float(_clock.get_day_duration(1))
	_clock.restore_state(1, 0, maxf(day_length - 45.0, 0.0))


func _setup_night() -> void:
	# Malam hari 7: skenario terberat (tabel hostile maksimum).
	_clock.restore_state(7, 1, 0.0)

	# Spawner/raid tidak boleh menambah populasi saat probe berjalan.
	for node_name in ["FaunaQuota", "NightSpawner", "RaidDirector"]:
		var system := _island.get_node_or_null(node_name)
		if system != null:
			system.set_process(false)

	var fauna := _island.get_node_or_null("Fauna")
	if fauna == null:
		_fail("node Fauna tidak ditemukan")
		return
	for child in fauna.get_children():
		child.queue_free()
	await get_tree().process_frame

	# Pemain tidak boleh mati selama pengukuran: HP besar lewat jalur resmi.
	if _stats != null:
		_stats.add_modifier(&"perf_probe", &"max_hp", StatModifier.Kind.FLAT, 100000.0)
		_stats.set_hp(_stats.get_max_hp())

	# 12 boar mengelilingi pemain pada jarak 300-360 px (dalam LOD dekat).
	for index in BOAR_COUNT:
		var boar := BOAR_SCENE.instantiate() as WildBoar
		if boar == null:
			continue
		boar.clock = _clock
		var angle := TAU * float(index) / float(BOAR_COUNT)
		var radius := 300.0 + 30.0 * float(index % 3)
		boar.position = _player.position + Vector2(cos(angle), sin(angle)) * radius
		fauna.add_child(boar)
		boar.forced_hostile = true
		boar.set_temperament(FaunaBase.Temperament.HOSTILE)
		boar.apply_night_scaling(1.2, 1.2)


## Ablasi: buang seluruh populasi fauna setelah skenario disiapkan.
func _free_fauna() -> void:
	var fauna := _island.get_node_or_null("Fauna")
	if fauna == null:
		return
	for child in fauna.get_children():
		child.queue_free()
	await get_tree().process_frame


# --- Laporan ----------------------------------------------------------------

func _finish() -> void:
	var frames: Array = _samples.slice(DROP_SAMPLES)
	if frames.is_empty():
		frames = _samples

	var frame_ms: Array[float] = []
	var process_ms: Array[float] = []
	var physics_ms: Array[float] = []
	var draw_calls: Array[float] = []
	var primitives: Array[float] = []
	for sample in frames:
		frame_ms.append(float(sample["frame_ms"]))
		process_ms.append(float(sample["process_ms"]))
		physics_ms.append(float(sample["physics_ms"]))
		draw_calls.append(float(sample["draw_calls"]))
		primitives.append(float(sample["primitives"]))

	var mean_frame := _mean(frame_ms)
	var result := {
		"scenario": _scenario,
		"tag": _tag,
		"vsync": _vsync,
		"seconds": _seconds,
		"frames": frames.size(),
		"fps_mean": 1000.0 / mean_frame if mean_frame > 0.0 else 0.0,
		"frame_ms_mean": mean_frame,
		"frame_ms_p50": _percentile(frame_ms, 0.50),
		"frame_ms_p95": _percentile(frame_ms, 0.95),
		"frame_ms_p99": _percentile(frame_ms, 0.99),
		"process_ms_mean": _mean(process_ms),
		"process_ms_p95": _percentile(process_ms, 0.95),
		"physics_ms_mean": _mean(physics_ms),
		"physics_ms_p95": _percentile(physics_ms, 0.95),
		"draw_calls_mean": int(round(_mean(draw_calls))),
		"primitives_mean": int(round(_mean(primitives))),
		"fauna_mode": _fauna_mode,
		"fauna_count": (_island.get_node_or_null("Fauna").get_child_count()
			if _island.get_node_or_null("Fauna") != null else 0),
		"node_count": get_tree().get_node_count(),
		"object_count": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"engine_max_fps": Engine.max_fps,
		"display_vsync": DisplayServer.window_get_vsync_mode(),
	}

	print("PERF_RESULT " + JSON.stringify(result))
	var path := "user://perf_%s_%s_%s.json" % [_tag, _scenario, _vsync]
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(result, "  "))
		file.close()
		print("PERF_SAVED " + ProjectSettings.globalize_path(path))

	get_tree().quit(0)


func _mean(values: Array[float]) -> float:
	if values.is_empty():
		return 0.0
	var total := 0.0
	for value in values:
		total += value
	return total / float(values.size())


func _percentile(values: Array[float], ratio: float) -> float:
	if values.is_empty():
		return 0.0
	var sorted := values.duplicate()
	sorted.sort()
	var index := clampi(int(floor(float(sorted.size() - 1) * ratio)), 0, sorted.size() - 1)
	return float(sorted[index])


# --- Argumen / lingkungan ---------------------------------------------------

func _parse_args() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--scenario="):
			_scenario = String(arg.get_slice("=", 1))
		elif arg.begins_with("--seconds="):
			_seconds = maxf(float(arg.get_slice("=", 1)), 1.0)
		elif arg.begins_with("--vsync="):
			_vsync = String(arg.get_slice("=", 1))
		elif arg.begins_with("--tag="):
			_tag = String(arg.get_slice("=", 1))
		elif arg.begins_with("--fauna="):
			_fauna_mode = String(arg.get_slice("=", 1))
	if not SCENARIOS.has(_scenario):
		push_error("perf_probe: skenario tidak dikenal '%s'; memakai day" % _scenario)
		_scenario = "day"


func _apply_vsync() -> void:
	match _vsync:
		"off":
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		"on":
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
		_:
			pass


func _fail(message: String) -> void:
	push_error("PERF_ERROR " + message)
	print("PERF_ERROR " + message)
	get_tree().quit(2)
