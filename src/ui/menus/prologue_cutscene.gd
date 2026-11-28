class_name PrologueCutscene
extends Control

## Cutscene prolog bergaya slideshow sinematik berlapis (2.5D).
## Diputar saat pemain menekan "Mulai" di menu utama, lalu berpindah mulus ke
## island.tscn sambil memanaskan preload di latar belakang.
##
## Untuk mengganti placeholder polygon dengan ilustrasi final, cukup buka
## `res://src/data/configs/ui/prologue_config.tres` di Inspector dan isi
## `background_texture` / `subject_texture` / `foreground_texture` pada tiap slide.

signal slide_started(index: int)
signal finished(skipped: bool)

const DEFAULT_CONFIG_PATH := "res://src/data/configs/ui/prologue_config.tres"
const ENV_SKIP := "GIMERSIA_SKIP_PROLOGUE"


## Pembungkus tipis ResourceLoader threaded agar mudah di-stub di unit test.
class DefaultLoader extends RefCounted:
	func exists(path: String) -> bool:
		return not path.is_empty() and ResourceLoader.exists(path)

	func request(path: String) -> int:
		return ResourceLoader.load_threaded_request(path)

	func status(path: String) -> Dictionary:
		var progress: Array = []
		var state := ResourceLoader.load_threaded_get_status(path, progress)
		var value := float(progress[0]) if not progress.is_empty() else 0.0
		return {"state": state, "progress": value}

	func get_packed(path: String) -> PackedScene:
		return ResourceLoader.load_threaded_get(path) as PackedScene


@export var config: PrologueConfig
## Jika true, cutscene berjalan sebagai overlay di atas scene aktif (mis.
## EndingCutscene di atas main.tscn) dan tidak mengganti scene atau merestart jam.
@export var overlay_mode: bool = false
@export var env_skip_key: String = ENV_SKIP

## Loader yang bisa di-inject di unit test sebelum _ready().
var loader: RefCounted

@onready var _backdrop: ColorRect = $Backdrop
@onready var _stage: Control = $Stage
@onready var _bg_holder: Control = $Stage/BackgroundHolder
@onready var _bg_fallback: PrologueStageFx = $Stage/BackgroundHolder/BgFallback
@onready var _bg_texture: TextureRect = $Stage/BackgroundHolder/BgTexture
@onready var _subject_holder: Control = $Stage/SubjectHolder
@onready var _subject_fallback: PrologueStageFx = $Stage/SubjectHolder/SubjectFallback
@onready var _subject_texture: TextureRect = $Stage/SubjectHolder/SubjectTexture
@onready var _fg_texture: TextureRect = $Stage/ForegroundTexture
@onready var _atmosphere_fx: PrologueStageFx = $Stage/AtmosphereFx
@onready var _flash_rect: ColorRect = $FlashOverlay
@onready var _letterbox_top: ColorRect = $LetterboxTop
@onready var _letterbox_bottom: ColorRect = $LetterboxBottom
@onready var _caption_panel: PanelContainer = $CaptionPanel
@onready var _caption_label: Label = $CaptionPanel/Margin/CaptionLabel
@onready var _hint_label: Label = $HintLabel
@onready var _skip_button: Button = $SkipButton
@onready var _fade_rect: ColorRect = $ScreenFade

var _active_config: PrologueConfig
var _sequencer: PrologueSequencer
var _next_path: String = ""
var _loading_started: bool = false
var _transitioning_out: bool = false
var _fade_elapsed: float = 0.0
var _switched: bool = false
var _was_skipped: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not overlay_mode:
		var clock := get_node_or_null("/root/DayNightManager")
		if clock != null and clock.has_method(&"set_time_scale"):
			clock.set_time_scale(0.0)

	_active_config = _resolve_config()
	if loader == null:
		loader = DefaultLoader.new()

	_apply_static_ui()
	_skip_button.pressed.connect(_on_skip_pressed)

	_sequencer = PrologueSequencer.new()
	_sequencer.slide_started.connect(_on_slide_started)
	_sequencer.finished.connect(_on_sequencer_finished)

	if not overlay_mode:
		_start_next_scene_preload()

	var skip_env := env_skip_key if not env_skip_key.is_empty() else ENV_SKIP
	var dev_or_env_skip := _active_config.dev_skip or OS.get_environment(skip_env) == "1"
	if dev_or_env_skip or not _active_config.enabled or _active_config.slides.is_empty():
		_sequencer.setup(_active_config)
		if not _sequencer.is_finished():
			_sequencer.force_finish(true)
		return

	_sequencer.setup(_active_config)
	_update_layout()
	_apply_visual_state()


func _process(delta: float) -> void:
	if _switched:
		return
	if _transitioning_out:
		_tick_exit_transition(delta)
		return
	if _sequencer == null:
		return
	_sequencer.tick(delta)
	if not _transitioning_out and not _switched:
		_apply_visual_state()


func _input(event: InputEvent) -> void:
	if _switched or _transitioning_out or _sequencer == null:
		return
	if event == null:
		return
	if event.is_action_pressed(&"ui_cancel"):
		_on_skip_pressed()
		_mark_input_handled()
		return
	if _is_advance_event(event):
		# Jangan telan klik yang jatuh tepat di atas tombol Lewati.
		if event is InputEventMouseButton and _skip_button.visible:
			if _skip_button.get_global_rect().has_point((event as InputEventMouseButton).position):
				return
		_sequencer.advance_input()
		if not _transitioning_out and not _switched:
			_apply_visual_state()
		_mark_input_handled()


func get_sequencer() -> PrologueSequencer:
	return _sequencer


# --- Overridable hooks (untuk unit test) ------------------------------------

func _change_scene(packed: PackedScene) -> void:
	var tree := get_tree()
	if tree == null or packed == null:
		return
	tree.change_scene_to_packed(packed)


func _change_scene_direct(path: String) -> int:
	var tree := get_tree()
	if tree == null or path.is_empty():
		return ERR_CANT_OPEN
	return tree.change_scene_to_file(path)


func _restart_clock_for_new_run() -> void:
	var clock := get_node_or_null("/root/DayNightManager")
	if clock != null and clock.has_method(&"restart"):
		clock.restart()


# --- Internal ---------------------------------------------------------------

func _resolve_config() -> PrologueConfig:
	if config != null:
		return config
	if ResourceLoader.exists(DEFAULT_CONFIG_PATH):
		var loaded := ResourceLoader.load(DEFAULT_CONFIG_PATH) as PrologueConfig
		if loaded != null:
			return loaded
	return PrologueConfig.new()


func _apply_static_ui() -> void:
	_backdrop.color = _active_config.background_color
	_fade_rect.color = _active_config.background_color
	_fade_rect.visible = false
	_fade_rect.modulate.a = 0.0
	_flash_rect.visible = false
	_flash_rect.modulate.a = 0.0
	_skip_button.text = _active_config.skip_label
	_skip_button.visible = _active_config.skip_enabled
	_hint_label.text = _active_config.advance_hint
	_hint_label.visible = not _active_config.advance_hint.is_empty()
	_bg_fallback.role = PrologueStageFx.LayerRole.BACKGROUND_FALLBACK
	_subject_fallback.role = PrologueStageFx.LayerRole.SUBJECT_FALLBACK
	_atmosphere_fx.role = PrologueStageFx.LayerRole.ATMOSPHERE_OVERLAY
	if not resized.is_connected(_update_layout):
		resized.connect(_update_layout)


func _update_layout() -> void:
	var vp := _viewport_size()
	var bar_h := clampf(_active_config.letterbox_height_ratio, 0.0, 0.25) * vp.y
	_letterbox_top.offset_bottom = bar_h
	_letterbox_bottom.offset_top = -bar_h
	_bg_holder.pivot_offset = vp * 0.5
	_subject_holder.pivot_offset = _subject_holder.size * 0.5


func _start_next_scene_preload() -> void:
	_next_path = _active_config.next_scene_path.strip_edges()
	if _next_path.is_empty() or not _path_exists(_next_path):
		return
	var err := int(loader.call(&"request", _next_path))
	if err == OK:
		_loading_started = true


func _path_exists(path: String) -> bool:
	if loader != null and loader.has_method(&"exists"):
		return bool(loader.call(&"exists", path))
	return ResourceLoader.exists(path)


func _on_slide_started(index: int) -> void:
	_bind_slide_textures(_sequencer.current_slide())
	slide_started.emit(index)


func _bind_slide_textures(slide: PrologueSlide) -> void:
	if slide == null:
		return
	var has_bg := slide.background_texture != null
	_bg_texture.texture = slide.background_texture
	_bg_texture.visible = has_bg
	_bg_fallback.visible = not has_bg

	var has_subject_tex := slide.subject_texture != null
	var has_subject_fallback := (
		not has_subject_tex
		and (
			slide.fx_preset == PrologueSlide.FxPreset.STORM
			or slide.fx_preset == PrologueSlide.FxPreset.DIVE_CRASH
			or slide.fx_preset == PrologueSlide.FxPreset.ENDING_FLARE
			or slide.fx_preset == PrologueSlide.FxPreset.ENDING_SHIP
			or slide.fx_preset == PrologueSlide.FxPreset.GAMEOVER_SHIP_PASS
		)
	)
	_subject_texture.texture = slide.subject_texture
	_subject_texture.visible = has_subject_tex
	_subject_fallback.visible = has_subject_fallback
	_subject_holder.visible = has_subject_tex or has_subject_fallback

	_fg_texture.texture = slide.foreground_texture
	_fg_texture.visible = slide.foreground_texture != null

	_caption_label.text = slide.caption
	_caption_panel.visible = not slide.caption.is_empty()


func _apply_visual_state() -> void:
	if _sequencer == null:
		return
	var slide := _sequencer.current_slide()
	if slide == null:
		_stage.modulate.a = 0.0
		_caption_panel.visible = false
		return

	var vp := _viewport_size()
	var t := _sequencer.slide_progress()
	var elapsed := _sequencer.slide_elapsed()
	var alpha := _sequencer.slide_alpha()

	_stage.modulate.a = alpha

	# Shake kamera di sekitar posisi tengah
	var shake := Vector2.ZERO
	if slide.shake_intensity > 0.0 and alpha > 0.0:
		var amp := slide.shake_intensity * (0.65 + 0.35 * t)
		shake = Vector2(
			sin(elapsed * 43.0) * amp,
			cos(elapsed * 37.0) * amp * 0.85
		)
	_stage.position = shake

	# Ken Burns (zoom + pan) background
	var bg_zoom := lerpf(slide.bg_zoom_from, slide.bg_zoom_to, t)
	var bg_pan := slide.bg_pan_from.lerp(slide.bg_pan_to, t)
	_bg_holder.pivot_offset = vp * 0.5
	_bg_holder.scale = Vector2(bg_zoom, bg_zoom)
	_bg_holder.position = bg_pan

	# Gerakan & turbulensi subjek (pesawat, dsb.)
	var subj_norm := slide.subject_start_pos.lerp(slide.subject_end_pos, t)
	var subj_center := Vector2(subj_norm.x * vp.x, subj_norm.y * vp.y)
	var bob_y := sin(elapsed * 5.2) * slide.turbulence_amp
	var roll_deg := cos(elapsed * 3.8) * (slide.turbulence_amp * 0.45)
	subj_center.y += bob_y

	var subj_scale := lerpf(slide.subject_start_scale, slide.subject_end_scale, t)
	var subj_rot_deg := lerpf(slide.subject_start_rot_deg, slide.subject_end_rot_deg, t) + roll_deg
	var subj_rot_rad := deg_to_rad(subj_rot_deg)

	_subject_holder.pivot_offset = _subject_holder.size * 0.5
	_subject_holder.position = subj_center - _subject_holder.size * 0.5
	_subject_holder.scale = Vector2(subj_scale, subj_scale)
	_subject_holder.rotation = subj_rot_rad

	# Update procedural polygon & overlay FX
	if _bg_fallback.visible:
		_bg_fallback.update_state(slide.fx_preset, elapsed, t)
	if _subject_fallback.visible:
		_subject_fallback.update_state(slide.fx_preset, elapsed, t, subj_center, subj_rot_rad, subj_scale)
	_atmosphere_fx.update_state(slide.fx_preset, elapsed, t, subj_center, subj_rot_rad, subj_scale)

	# Kilatan akhir panel (mis. benturan jatuh)
	var flash_a := _sequencer.end_flash_strength()
	_flash_rect.visible = flash_a > 0.005
	if _flash_rect.visible:
		_flash_rect.color = slide.end_flash_color
		_flash_rect.modulate.a = flash_a

	# Caption typewriter
	if slide.caption.is_empty() or _sequencer.is_in_blackout():
		_caption_panel.visible = false
	else:
		_caption_panel.visible = true
		_caption_panel.modulate.a = alpha
		_caption_label.visible_characters = _sequencer.visible_caption_chars()


func _on_skip_pressed() -> void:
	if _switched or _transitioning_out or _sequencer == null:
		return
	_sequencer.skip_all()


func _on_sequencer_finished(skipped: bool) -> void:
	if _transitioning_out or _switched:
		return
	_was_skipped = skipped
	_transitioning_out = true
	_fade_elapsed = 0.0
	_skip_button.visible = false
	_hint_label.visible = false
	_fade_rect.visible = true
	_fade_rect.modulate.a = 0.0
	finished.emit(skipped)

	var fade_dur := maxf(_active_config.fade_to_game_seconds, 0.0)
	if skipped or fade_dur <= 0.01:
		_fade_rect.modulate.a = 1.0
		_try_finish_scene_switch()


func _tick_exit_transition(delta: float) -> void:
	var fade_dur := maxf(_active_config.fade_to_game_seconds, 0.01)
	if not _was_skipped:
		_fade_elapsed += delta
		_fade_rect.modulate.a = clampf(_fade_elapsed / fade_dur, 0.0, 1.0)
		if _fade_elapsed < fade_dur:
			return
	_try_finish_scene_switch()


func _try_finish_scene_switch() -> void:
	if _switched:
		return
	if overlay_mode:
		_switched = true
		return
	if _loading_started and not _next_path.is_empty():
		var info: Dictionary = loader.call(&"status", _next_path)
		var state := int(info.get("state", ResourceLoader.THREAD_LOAD_INVALID_RESOURCE))
		if state == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
		if state == ResourceLoader.THREAD_LOAD_LOADED:
			var packed := loader.call(&"get_packed", _next_path) as PackedScene
			if packed != null:
				_switched = true
				_restart_clock_for_new_run()
				_change_scene(packed)
				return
	_switched = true
	_restart_clock_for_new_run()
	_change_scene_direct(_next_path)


func _viewport_size() -> Vector2:
	var vp := get_viewport()
	if vp != null:
		var r := vp.get_visible_rect().size
		if r.x > 0.0 and r.y > 0.0:
			return r
	if size.x > 0.0 and size.y > 0.0:
		return size
	return Vector2(1280.0, 720.0)


func _is_advance_event(event: InputEvent) -> bool:
	if event.is_action_pressed(&"ui_accept"):
		return true
	if event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo:
			return key.keycode == KEY_SPACE or key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		return mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT
	if event is InputEventJoypadButton:
		return (event as InputEventJoypadButton).pressed
	return false


func _mark_input_handled() -> void:
	var vp := get_viewport()
	if vp != null:
		vp.set_input_as_handled()
