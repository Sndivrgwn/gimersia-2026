extends GutTest

## Baseline performa gameplay (Fase 0).
##
## Tes ini mengukur biaya CPU tick gameplay lewat jalur harness yang sama
## dengan tes integrasi lain: clock, needs, crafting, repair, combat,
## proficiency, spawner, kuota, dan tick fauna. HUD tidak ikut karena HUD
## berjalan di _process scene, bukan di advance_time(); FPS/GPU diukur oleh
## `tests/sandbox/perf_probe.tscn` pada mesin target.
##
## Catatan Fase 0: harness memanggil tick() di luar physics frame, sehingga
## BodySeparation memakai jalur fallback non-grid dan angkanya BUKAN biaya
## frame nyata (probe yang mengukur frame nyata). Karena itu ambang di sini
## sengaja longgar: plafon anti-regresi katastrofik, bukan target 16 ms.
## Target 16 ms baru dipasang setelah Fase 1-6 dan angka antar-mesin stabil.
## `BUDGET_MS` tetap dicetak sebagai pembanding.

const IslandHarness = preload("res://tests/integration/island_harness.gd")
const BOAR_SCENE: PackedScene = preload("res://src/entities/fauna/wild_boar/wild_boar.tscn")

const STEP := 1.0 / 60.0
const WARMUP_TICKS := 30
const MEASURE_TICKS := 240
## Anggaran satu frame 60 fps (target akhir, dicetak sebagai pembanding).
const BUDGET_MS := 16.0
## Plafon baseline Fase 0: longgar, hanya menangkap regresi katastrofik.
## Angka harness berayun ~50% antar-run di mesin yang sama (74 -> 110 ms),
## jadi jangan pakai plafon ketat sebelum pengukuran stabil.
const BASELINE_CEILING_MS := 180.0
const NIGHT_BOARS := 12

var _harness: IslandHarness


func before_each() -> void:
	_harness = IslandHarness.new()
	_harness.setup(self)


func after_each() -> void:
	if _harness != null:
		_harness.teardown()
		_harness = null


func test_perf_day_tick_budget() -> void:
	_harness.clock.restore_state(1, 0, 20.0)
	var ms_per_tick := _measure_ticks()
	_report("day", ms_per_tick)
	assert_lt(
		ms_per_tick,
		BASELINE_CEILING_MS,
		"Tick gameplay siang melewati plafon baseline Fase 0"
	)


func test_perf_dusk_tick_budget() -> void:
	var day_length := float(_harness.clock.get_day_duration(1))
	_harness.clock.restore_state(1, 0, maxf(day_length - 45.0, 0.0))
	var ms_per_tick := _measure_ticks()
	_report("dusk", ms_per_tick)
	assert_lt(
		ms_per_tick,
		BASELINE_CEILING_MS,
		"Tick gameplay senja melewati plafon baseline Fase 0"
	)


func test_perf_night_12_boars_tick_budget() -> void:
	_setup_night()
	var ms_per_tick := _measure_ticks()
	_report("night_12_boars", ms_per_tick)
	assert_lt(
		ms_per_tick,
		BASELINE_CEILING_MS,
		"Tick gameplay malam 12 boar melewati plafon baseline Fase 0"
	)


# --- Internal ---------------------------------------------------------------

func _measure_ticks() -> float:
	for _index in WARMUP_TICKS:
		_harness.advance_time(STEP)

	var started := Time.get_ticks_usec()
	for _index in MEASURE_TICKS:
		_harness.advance_time(STEP)
	var elapsed_us := Time.get_ticks_usec() - started
	return float(elapsed_us) / float(MEASURE_TICKS) / 1000.0


func _setup_night() -> void:
	# Malam hari 7 = tabel hostile maksimum; jangan biarkan spawner menambah
	# populasi di luar 12 boar yang diukur.
	_harness.clock.restore_state(7, 1, 0.0)
	for node_name in ["FaunaQuota", "NightSpawner", "RaidDirector"]:
		var system := _harness.island.get_node_or_null(node_name)
		if system != null:
			system.set_process(false)

	for child in _harness.fauna_parent.get_children():
		child.free()

	# Pemain tidak boleh mati di tengah pengukuran.
	_harness.stats.add_modifier(&"perf_test", &"max_hp", StatModifier.Kind.FLAT, 100000.0)
	_harness.stats.set_hp(_harness.stats.get_max_hp())

	for index in NIGHT_BOARS:
		var boar := BOAR_SCENE.instantiate() as WildBoar
		if boar == null:
			continue
		boar.clock = _harness.clock
		var angle := TAU * float(index) / float(NIGHT_BOARS)
		var radius := 300.0 + 30.0 * float(index % 3)
		boar.position = _harness.player.position + Vector2(cos(angle), sin(angle)) * radius
		_harness.fauna_parent.add_child(boar)
		boar.forced_hostile = true
		boar.set_temperament(FaunaBase.Temperament.HOSTILE)
		boar.apply_night_scaling(1.2, 1.2)


func _report(label: String, ms_per_tick: float) -> void:
	print(
		"PERF_TICK %s: %.3f ms/tick (%d ticks, target %.1f ms, plafon %.1f ms)"
		% [label, ms_per_tick, MEASURE_TICKS, BUDGET_MS, BASELINE_CEILING_MS]
	)
