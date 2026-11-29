extends RefCounted

## Transisi loading untuk memulai ulang run ("Coba lagi" di layar Game Over).
##
## Meniru persis transisi MULAI di menu utama: layar menggelap ke warna espresso,
## kotak loading kecil di kanan bawah ("Memuat pulau..." + bar) muncul, progress
## bar naik dengan smoothing `move_toward(..., delta * 260.0)`, lalu scene pulau
## dimuat di thread dan diganti. Scene baru memainkan fade masuknya sendiri
## (`island.gd` -> `ScreenFade.fade_in`) dengan warna yang sama, jadi pergantian
## scene tidak terlihat sebagai kedip.
##
## Di headless (tes GUT) tidak ada UI: scene langsung dimuat, callback dipanggil.

const GAME_SCENE := "res://scenes/main/main.tscn"
const ENTER_BG_COLOR := Color(0.122, 0.082, 0.063, 1.0)
const START_FADE_TIME := 0.30
const LOADING_LABEL := "Memuat pulau..."
## Setelah data siap tapi scene masih dibangun (main thread beku beberapa detik).
const PREPARING_LABEL := "Menyiapkan pulau..."
const FONT_PATH := "res://assets/fonts/nunito/Nunito-Medium.ttf"
const LOAD_TIMEOUT_SECONDS := 25.0


## Muat `path` di thread sambil menampilkan layar loading, lalu panggil
## `on_ready(packed_or_null)`. `packed` null berarti pemanggil sebaiknya
## memakai `change_scene_to_file()` sebagai jalan mundur.
static func load_then(
	tree: SceneTree,
	path: String,
	on_ready: Callable,
	loading_label: String = LOADING_LABEL,
	preparing_label: String = PREPARING_LABEL
) -> void:
	if path.is_empty() or not on_ready.is_valid():
		return
	if tree == null or tree.current_scene == null or DisplayServer.get_name() == "headless":
		on_ready.call(ResourceLoader.load(path) as PackedScene)
		return
	var driver := Driver.new()
	driver.tree = tree
	driver.path = path
	driver.on_ready = on_ready
	driver.loading_text = loading_label
	driver.preparing_text = preparing_label
	driver.name = "LoadingTransition"
	tree.current_scene.add_child(driver)


class Driver extends Node:
	const LAYER := 95
	const LOAD_TIMEOUT_SECONDS := 25.0
	const BAR_MIN := 10.0
	const BAR_SMOOTH_SPEED := 260.0

	var tree: SceneTree
	var path: String = ""
	var on_ready: Callable
	var loading_text: String = LOADING_LABEL
	var preparing_text: String = PREPARING_LABEL

	var _fade: ColorRect
	var _loading_box: VBoxContainer
	var _loading_bar: ProgressBar
	var _loading_label: Label
	var _elapsed: float = 0.0
	var _fade_done: bool = false
	var _requested: bool = false
	var _finished: bool = false
	var _prepared: bool = false
	var _prepared_frames: int = 0


	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		process_priority = -100
		_build_ui()
		_requested = ResourceLoader.load_threaded_request(path) == OK
		var tween := create_tween()
		tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tween.set_ignore_time_scale(true)
		tween.tween_property(_fade, "color:a", 1.0, START_FADE_TIME).set_trans(Tween.TRANS_SINE)
		tween.finished.connect(func() -> void: _fade_done = true, CONNECT_ONE_SHOT)


	func _process(delta: float) -> void:
		if _finished:
			return
		_elapsed += delta
		var progress: Array = []
		var status := ResourceLoader.load_threaded_get_status(path, progress) if _requested else ResourceLoader.THREAD_LOAD_FAILED
		# Bar sengaja ditahan di bawah 100 % sampai scene benar-benar dipasang:
		# build pulau memblokir main thread beberapa detik, dan bar 100 % yang
		# diam terasa seperti loading selesai tapi macet.
		var target := 98.0
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS and not progress.is_empty():
			target = clampf(float(progress[0]) * 100.0, 5.0, 95.0)
		elif status == ResourceLoader.THREAD_LOAD_LOADED:
			target = 98.0
			_mark_preparing()
		elif status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE or _elapsed >= LOAD_TIMEOUT_SECONDS:
			_finish()
			return

		if _loading_bar != null:
			_loading_bar.value = move_toward(_loading_bar.value, target, delta * BAR_SMOOTH_SPEED)

		# Beri 2 frame supaya label "Menyiapkan pulau..." sempat tergambar
		# sebelum main thread sibuk membangun scene.
		if _prepared:
			_prepared_frames += 1
		if status == ResourceLoader.THREAD_LOAD_LOADED and _fade_done and _prepared and _prepared_frames >= 2:
			_finish()


	func _mark_preparing() -> void:
		if _prepared:
			return
		_prepared = true
		if _loading_label != null:
			_loading_label.text = preparing_text


	func _finish() -> void:
		_finished = true
		set_process(false)
		if _loading_bar != null:
			_loading_bar.value = 100.0
		var packed: PackedScene = null
		if _requested:
			packed = ResourceLoader.load_threaded_get(path) as PackedScene
		if packed == null:
			packed = ResourceLoader.load(path) as PackedScene
		if on_ready.is_valid():
			on_ready.call(packed)


	## Sama dengan `_build_loading_ui()` di `main_menu.gd`: kotak kanan bawah.
	func _build_ui() -> void:
		var layer := CanvasLayer.new()
		layer.name = "LoadingScreen"
		layer.layer = LAYER
		layer.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(layer)

		_fade = ColorRect.new()
		_fade.name = "Fade"
		_fade.color = Color(ENTER_BG_COLOR.r, ENTER_BG_COLOR.g, ENTER_BG_COLOR.b, 0.0)
		_fade.mouse_filter = Control.MOUSE_FILTER_STOP
		_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		layer.add_child(_fade)

		_loading_box = VBoxContainer.new()
		_loading_box.name = "LoadingBox"
		_loading_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_loading_box.add_theme_constant_override("separation", 6)
		_loading_box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
		_loading_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		_loading_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
		_loading_box.offset_left = -280.0
		_loading_box.offset_top = -68.0
		_loading_box.offset_right = -32.0
		_loading_box.offset_bottom = -28.0
		layer.add_child(_loading_box)

		_loading_label = Label.new()
		_loading_label.name = "LoadingLabel"
		_loading_label.text = loading_text
		_loading_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_loading_label.add_theme_font_size_override("font_size", 12)
		var font := load(FONT_PATH) as Font
		if font != null:
			_loading_label.add_theme_font_override("font", font)
		_loading_label.add_theme_color_override("font_color", Color(0.968627, 0.945098, 0.898039, 0.9))
		_loading_box.add_child(_loading_label)

		_loading_bar = ProgressBar.new()
		_loading_bar.name = "LoadingBar"
		_loading_bar.min_value = 0.0
		_loading_bar.max_value = 100.0
		_loading_bar.value = BAR_MIN
		_loading_bar.show_percentage = false
		_loading_bar.custom_minimum_size = Vector2(248.0, 8.0)
		_loading_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE

		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(0.14, 0.1, 0.08, 0.85)
		bg.set_corner_radius_all(4)
		_loading_bar.add_theme_stylebox_override("background", bg)

		var fill := StyleBoxFlat.new()
		fill.bg_color = Color(0.922, 0.761, 0.451, 1.0)
		fill.set_corner_radius_all(4)
		_loading_bar.add_theme_stylebox_override("fill", fill)
		_loading_box.add_child(_loading_bar)
