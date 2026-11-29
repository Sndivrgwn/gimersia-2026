extends RefCounted

## Transisi loading untuk memulai ulang run ("Coba lagi" / Hari baru).
##
## Alurnya sama dengan MULAI di menu utama: layar menggelap, muncul layar loading
## (label + progress bar), scene dimuat di thread, lalu scene diganti. Scene baru
## memainkan fade masuknya sendiri (`island.gd` -> `ScreenFade.fade_in`), jadi
## pergantiannya tidak terlihat sebagai potongan keras.
##
## Di headless (tes GUT) tidak ada UI: scene langsung dimuat dan callback dipanggil.

const MIN_SHOW_SECONDS := 0.5
const LOAD_TIMEOUT_SECONDS := 20.0


## Muat `path` di thread sambil menampilkan layar loading, lalu panggil
## `on_ready(packed_or_null)`. `packed` null berarti pemanggil sebaiknya
## memakai `change_scene_to_file()` sebagai jalan mundur.
static func load_then(tree: SceneTree, path: String, on_ready: Callable, caption: String = "Memuat pulau...") -> void:
	if path.is_empty() or not on_ready.is_valid():
		return
	if tree == null or tree.current_scene == null or DisplayServer.get_name() == "headless":
		on_ready.call(ResourceLoader.load(path) as PackedScene)
		return
	var driver := Driver.new()
	driver.tree = tree
	driver.path = path
	driver.caption = caption
	driver.on_ready = on_ready
	driver.name = "LoadingTransition"
	tree.current_scene.add_child(driver)


class Driver extends Node:
	const MIN_SHOW_SECONDS := 0.5
	const LOAD_TIMEOUT_SECONDS := 20.0
	const FADE_TIME := 0.2
	const LAYER := 95
	const BG_COLOR := Color(0.122, 0.078, 0.055, 1.0)
	const TRACK_COLOR := Color(0.14, 0.1, 0.08, 0.85)
	const ACCENT_COLOR := Color(0.922, 0.761, 0.451, 1.0)
	const TEXT_COLOR := Color(0.968627, 0.945098, 0.898039, 0.9)
	const FONT_PATH := "res://assets/fonts/nunito/Nunito-Medium.ttf"

	var tree: SceneTree
	var path: String = ""
	var caption: String = "Memuat pulau..."
	var on_ready: Callable

	var _content: Control
	var _bar: ProgressBar
	var _elapsed: float = 0.0
	var _requested: bool = false
	var _finished: bool = false


	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		process_priority = -100
		_build_ui()
		_requested = ResourceLoader.load_threaded_request(path) == OK
		var tween := create_tween()
		tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tween.set_ignore_time_scale(true)
		tween.tween_property(_content, "modulate:a", 1.0, FADE_TIME).set_trans(Tween.TRANS_SINE)


	func _process(delta: float) -> void:
		if _finished:
			return
		_elapsed += delta
		var progress: Array = []
		var status := ResourceLoader.load_threaded_get_status(path, progress) if _requested else ResourceLoader.THREAD_LOAD_FAILED
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			if _bar != null and progress.size() > 0:
				_bar.value = clampf(float(progress[0]), 0.0, 1.0)
			return
		if _elapsed < MIN_SHOW_SECONDS:
			return
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			_finish()
		elif status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE or _elapsed >= LOAD_TIMEOUT_SECONDS:
			_finish()


	func _finish() -> void:
		_finished = true
		set_process(false)
		if _bar != null:
			_bar.value = 1.0
		var packed: PackedScene = null
		if _requested:
			packed = ResourceLoader.load_threaded_get(path) as PackedScene
		if packed == null:
			packed = ResourceLoader.load(path) as PackedScene
		if on_ready.is_valid():
			on_ready.call(packed)


	func _build_ui() -> void:
		var layer := CanvasLayer.new()
		layer.name = "LoadingScreen"
		layer.layer = LAYER
		layer.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(layer)

		_content = Control.new()
		_content.name = "Content"
		_content.modulate = Color(1, 1, 1, 0)
		_content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_content.mouse_filter = Control.MOUSE_FILTER_STOP
		layer.add_child(_content)

		var bg := ColorRect.new()
		bg.name = "Background"
		bg.color = BG_COLOR
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_content.add_child(bg)

		var center := CenterContainer.new()
		center.name = "Center"
		center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_content.add_child(center)

		var box := VBoxContainer.new()
		box.name = "Box"
		box.add_theme_constant_override("separation", 10)
		center.add_child(box)

		var label := Label.new()
		label.name = "LoadingLabel"
		label.text = caption
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 14)
		label.add_theme_color_override("font_color", TEXT_COLOR)
		var font := load(FONT_PATH) as Font
		if font != null:
			label.add_theme_font_override("font", font)
		box.add_child(label)

		_bar = ProgressBar.new()
		_bar.name = "LoadingBar"
		_bar.min_value = 0.0
		_bar.max_value = 1.0
		_bar.value = 0.0
		_bar.show_percentage = false
		_bar.custom_minimum_size = Vector2(248.0, 8.0)
		_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE

		var track := StyleBoxFlat.new()
		track.bg_color = TRACK_COLOR
		track.set_corner_radius_all(4)
		_bar.add_theme_stylebox_override("background", track)

		var fill := StyleBoxFlat.new()
		fill.bg_color = ACCENT_COLOR
		fill.set_corner_radius_all(4)
		_bar.add_theme_stylebox_override("fill", fill)
		box.add_child(_bar)
