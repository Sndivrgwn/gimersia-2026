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
signal transition_started
signal transition_finished

const DEFAULT_CONFIG_PATH := "res://src/data/configs/ui/prologue_config.tres"
const ENV_SKIP := "GIMERSIA_SKIP_PROLOGUE"
const ENTER_BG_COLOR := Color(0.122, 0.082, 0.063, 1.0)
const SKIP_FADE_SECONDS := 0.25


## Pembungkus tipis ResourceLoader threaded agar mudah di-stub di unit test.
class DefaultLoader extends RefCounted:
	func exists(path: String) -> bool:
		return not path.is_empty() and ResourceLoader.exists(path)

	func request(path: String) -> int:
		var current_state := ResourceLoader.load_threaded_get_status(path)
		if current_state == ResourceLoader.THREAD_LOAD_IN_PROGRESS or current_state == ResourceLoader.THREAD_LOAD_LOADED:
			return OK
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
var _fade_done: bool = false
var _switched: bool = false
var _was_skipped: bool = false
var _bypass_transition: bool = false
var _loading_box: VBoxContainer
var _loading_bar: ProgressBar
var _loading_label: Label
var _active_overlay: IrisOverlay
var _cutscene_amb_a: AudioStreamPlayer
var _cutscene_amb_b: AudioStreamPlayer
var _end_flash_sfx_played: bool = false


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
	if not overlay_mode:
		_build_loading_ui()
	_skip_button.pressed.connect(_on_skip_pressed)

	_sequencer = PrologueSequencer.new()
	_sequencer.slide_started.connect(_on_slide_started)
	_sequencer.finished.connect(_on_sequencer_finished)

	if not overlay_mode:
		_start_next_scene_preload()

	var skip_env := env_skip_key if not env_skip_key.is_empty() else ENV_SKIP
	var dev_or_env_skip := _active_config.dev_skip or OS.get_environment(skip_env) == "1"
	_bypass_transition = dev_or_env_skip or not _active_config.enabled or _active_config.slides.is_empty()
	if _bypass_transition:
		_sequencer.setup(_active_config)
		if not _sequencer.is_finished():
			_sequencer.force_finish(true)
		return

	_prepare_cutscene_audio()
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


func _create_iris_overlay() -> IrisOverlay:
	return IrisOverlay.new()


func get_active_overlay() -> IrisOverlay:
	return _active_overlay if is_instance_valid(_active_overlay) else null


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
	var slide := _sequencer.current_slide()
	_bind_slide_textures(slide)
	_play_slide_audio(slide)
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
		and not has_bg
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
		if not _end_flash_sfx_played and flash_a >= 0.25 and slide.fx_preset == PrologueSlide.FxPreset.DIVE_CRASH:
			_end_flash_sfx_played = true
			_stop_cutscene_ambience()
			var audio := _audio()
			if audio != null and audio.has_method(&"play_file"):
				audio.call(&"play_file", "res://assets/audio/sfx/explosions/explosion-big.ogg", &"SFX", 0.0, 0.0)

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
	_stop_cutscene_ambience()
	_was_skipped = skipped
	_transitioning_out = true
	_fade_elapsed = 0.0
	_fade_done = false
	_skip_button.visible = false
	_hint_label.visible = false
	_fade_rect.color = _active_config.background_color if overlay_mode else ENTER_BG_COLOR
	_fade_rect.visible = true
	_fade_rect.modulate.a = 0.0
	if not overlay_mode and not _bypass_transition and _loading_box != null:
		_loading_box.visible = true
		_loading_box.z_index = 10
		_loading_bar.value = 10.0
	finished.emit(skipped)

	var fade_dur := _effective_fade_duration()
	if _bypass_transition or fade_dur <= 0.01:
		_fade_rect.modulate.a = 1.0
		_fade_done = true
		_try_finish_scene_switch(0.0)


func _effective_fade_duration() -> float:
	if _bypass_transition:
		return 0.0
	var fade_dur := maxf(_active_config.fade_to_game_seconds, 0.0)
	if _was_skipped and not overlay_mode:
		return minf(fade_dur, SKIP_FADE_SECONDS)
	if _was_skipped and overlay_mode:
		return 0.0
	return fade_dur


func _tick_exit_transition(delta: float) -> void:
	if not _fade_done:
		var fade_dur := maxf(_effective_fade_duration(), 0.01)
		_fade_elapsed += delta
		_fade_rect.modulate.a = clampf(_fade_elapsed / fade_dur, 0.0, 1.0)
		if _fade_elapsed >= fade_dur:
			_fade_rect.modulate.a = 1.0
			_fade_done = true
	_try_finish_scene_switch(delta)


func _try_finish_scene_switch(delta: float) -> void:
	if _switched:
		return
	if overlay_mode:
		if _fade_done:
			_switched = true
		return
	if _loading_started and not _next_path.is_empty():
		var info: Dictionary = loader.call(&"status", _next_path)
		var state := int(info.get("state", ResourceLoader.THREAD_LOAD_INVALID_RESOURCE))
		var target := 100.0
		if state == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			target = clampf(float(info.get("progress", 0.0)) * 100.0, 5.0, 95.0)
			if _loading_bar != null:
				_loading_bar.value = move_toward(_loading_bar.value, target, delta * 260.0)
			return
		if state == ResourceLoader.THREAD_LOAD_LOADED:
			if _loading_bar != null and _loading_box != null and _loading_box.visible:
				if _effective_fade_duration() <= 0.01:
					_loading_bar.value = 100.0
				else:
					_loading_bar.value = move_toward(_loading_bar.value, 100.0, delta * 260.0)
			if not _fade_done:
				return
			if _loading_bar != null and _loading_box != null and _loading_box.visible and _loading_bar.value < 99.5:
				return
			var packed := loader.call(&"get_packed", _next_path) as PackedScene
			if packed != null:
				_finish_enter_game(packed)
				return
		if not _fade_done:
			return
	elif not _fade_done:
		return
	_finish_enter_game(null)


func _finish_enter_game(packed: PackedScene) -> void:
	_switched = true
	_restart_clock_for_new_run()
	var overlay := _mount_enter_iris()
	if packed != null:
		_change_scene(packed)
	else:
		_change_scene_direct(_next_path)
	if overlay != null:
		overlay.start_after_next_frame()


func _mount_enter_iris() -> IrisOverlay:
	if overlay_mode or _bypass_transition:
		return null
	var tree := get_tree()
	if tree == null or tree.root == null:
		return null
	var cfg := SplashConfig.new()
	cfg.background_color = ENTER_BG_COLOR
	cfg.transition_duration = 0.85
	cfg.transition_softness = 0.04
	cfg.transition_hold_before = 0.12
	cfg.transition_start_radius = 0.0
	cfg.transition_ease = SplashConfig.TransitionEase.EASE_OUT
	cfg.transition_block_input = true
	var overlay := _create_iris_overlay()
	if overlay == null:
		return null
	if not overlay.setup(cfg):
		overlay.free()
		return null
	_active_overlay = overlay
	tree.root.add_child(overlay)
	overlay.finished.connect(_on_transition_finished, CONNECT_ONE_SHOT)
	transition_started.emit()
	return overlay


func _on_transition_finished() -> void:
	_active_overlay = null
	transition_finished.emit()


func _build_loading_ui() -> void:
	_loading_box = VBoxContainer.new()
	_loading_box.name = "LoadingBox"
	_loading_box.visible = false
	_loading_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_loading_box.add_theme_constant_override("separation", 6)
	_loading_box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_loading_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_loading_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_loading_box.offset_left = -280.0
	_loading_box.offset_top = -68.0
	_loading_box.offset_right = -32.0
	_loading_box.offset_bottom = -28.0
	add_child(_loading_box)

	_loading_label = Label.new()
	_loading_label.name = "LoadingLabel"
	_loading_label.text = "Memuat pulau..."
	_loading_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_loading_label.add_theme_font_size_override("font_size", 12)
	_loading_label.add_theme_font_override("font", load("res://assets/fonts/nunito/Nunito-Medium.ttf"))
	_loading_label.add_theme_color_override("font_color", Color(0.968627, 0.945098, 0.898039, 0.9))
	_loading_box.add_child(_loading_label)

	_loading_bar = ProgressBar.new()
	_loading_bar.name = "LoadingBar"
	_loading_bar.min_value = 0.0
	_loading_bar.max_value = 100.0
	_loading_bar.value = 0.0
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


func _exit_tree() -> void:
	_stop_cutscene_ambience()
	if _loading_started and not _switched and loader is DefaultLoader and not _next_path.is_empty():
		if ResourceLoader.load_threaded_get_status(_next_path) == ResourceLoader.THREAD_LOAD_LOADED:
			var _discarded := ResourceLoader.load_threaded_get(_next_path)


# --- Audio Cutscene ---------------------------------------------------------

func _audio() -> Node:
	return get_node_or_null("/root/AudioManager")


func _prepare_cutscene_audio() -> void:
	var audio := _audio()
	if audio != null:
		if not overlay_mode and audio.has_method(&"stop_music"):
			audio.call(&"stop_music")
		if audio.has_method(&"stop_ambience"):
			audio.call(&"stop_ambience", true)
		if audio.has_method(&"stop_all_loops"):
			audio.call(&"stop_all_loops")
	if _cutscene_amb_a == null:
		_cutscene_amb_a = AudioStreamPlayer.new()
		_cutscene_amb_a.name = "CutsceneAmbienceA"
		_cutscene_amb_a.bus = &"Ambience"
		add_child(_cutscene_amb_a)
	if _cutscene_amb_b == null:
		_cutscene_amb_b = AudioStreamPlayer.new()
		_cutscene_amb_b.name = "CutsceneAmbienceB"
		_cutscene_amb_b.bus = &"Ambience"
		add_child(_cutscene_amb_b)


func _stop_cutscene_ambience() -> void:
	if _cutscene_amb_a != null and is_instance_valid(_cutscene_amb_a):
		_cutscene_amb_a.stop()
	if _cutscene_amb_b != null and is_instance_valid(_cutscene_amb_b):
		_cutscene_amb_b.stop()


func _play_cutscene_loop(player: AudioStreamPlayer, path: String, volume_db: float) -> void:
	if player == null or not is_instance_valid(player) or not ResourceLoader.exists(path):
		return
	var stream := load(path) as AudioStream
	if stream == null:
		return
	if stream is AudioStreamOggVorbis:
		var dup := stream.duplicate() as AudioStreamOggVorbis
		dup.loop = true
		stream = dup
	player.stream = stream
	player.volume_db = volume_db
	player.play()


func _play_slide_audio(slide: PrologueSlide) -> void:
	if _bypass_transition or slide == null:
		return
	_end_flash_sfx_played = false
	_stop_cutscene_ambience()
	var audio := _audio()
	match slide.fx_preset:
		PrologueSlide.FxPreset.STORM:
			_play_cutscene_loop(_cutscene_amb_a, "res://assets/audio/ambience/rain.ogg", -6.0)
			_play_cutscene_loop(_cutscene_amb_b, "res://assets/audio/ambience/wind.ogg", -8.0)
			if audio != null and audio.has_method(&"play_file"):
				audio.call(&"play_file", "res://assets/audio/sfx/magic/lightning.ogg", &"SFX", -3.0, 0.0)
		PrologueSlide.FxPreset.COCKPIT_ALARM:
			_play_cutscene_loop(_cutscene_amb_a, "res://assets/audio/ambience/rain.ogg", -10.0)
			_play_cutscene_loop(_cutscene_amb_b, "res://assets/audio/ambience/wind.ogg", -10.0)
			if audio != null and audio.has_method(&"play_file"):
				audio.call(&"play_file", "res://assets/audio/sfx/moments/alarm.ogg", &"SFX", -4.0, 0.0)
		PrologueSlide.FxPreset.DIVE_CRASH:
			_play_cutscene_loop(_cutscene_amb_a, "res://assets/audio/ambience/wind.ogg", -4.0)
		PrologueSlide.FxPreset.MORNING_SMOKE:
			_play_cutscene_loop(_cutscene_amb_a, "res://assets/audio/ambience/ambience_beach_ocean.ogg", -7.0)
			if audio != null and audio.has_method(&"play"):
				audio.call(&"play", &"dawn_transition", -4.0, 0.0)
		PrologueSlide.FxPreset.ENDING_FLARE:
			_play_cutscene_loop(_cutscene_amb_a, "res://assets/audio/ambience/ambience_beach_ocean.ogg", -8.0)
			if audio != null and audio.has_method(&"play"):
				audio.call(&"play", &"flare_launch", 0.0, 0.0)
		PrologueSlide.FxPreset.ENDING_SHIP:
			_play_cutscene_loop(_cutscene_amb_a, "res://assets/audio/ambience/ambience_beach_ocean.ogg", -6.0)
			if audio != null and audio.has_method(&"play"):
				audio.call(&"play", &"ship_horn", -1.0, 0.0)
		PrologueSlide.FxPreset.ENDING_SAIL_AWAY:
			_play_cutscene_loop(_cutscene_amb_a, "res://assets/audio/ambience/ambience_beach_ocean.ogg", -7.0)
			_play_cutscene_loop(_cutscene_amb_b, "res://assets/audio/ambience/ambience_beach_wind.ogg", -10.0)
			if audio != null and audio.has_method(&"play_sting"):
				audio.call(&"play_sting", &"music_victory", -6.0, 10.0)
		PrologueSlide.FxPreset.ENDING_SUNRISE:
			_play_cutscene_loop(_cutscene_amb_a, "res://assets/audio/ambience/ambience_beach_ocean.ogg", -8.0)
			if audio != null and audio.has_method(&"play"):
				audio.call(&"play", &"dawn_transition", -4.0, 0.0)
		PrologueSlide.FxPreset.GAMEOVER_CAMPFIRE:
			_play_cutscene_loop(_cutscene_amb_a, "res://assets/audio/ambience/ambience_night.ogg", -7.0)
			if audio != null and audio.has_method(&"play"):
				audio.call(&"play", &"campfire_out", -2.0, 0.0)
		PrologueSlide.FxPreset.GAMEOVER_SHIP_PASS:
			_play_cutscene_loop(_cutscene_amb_a, "res://assets/audio/ambience/ambience_beach_ocean.ogg", -7.0)
			if audio != null and audio.has_method(&"play"):
				audio.call(&"play", &"ship_horn", -10.0, 0.0)
		PrologueSlide.FxPreset.GAMEOVER_SILENT_ISLAND:
			_play_cutscene_loop(_cutscene_amb_a, "res://assets/audio/ambience/ambience_beach_wind.ogg", -8.0)
			if audio != null and audio.has_method(&"play_music"):
				audio.call(&"play_music", &"music_game_over", -5.0)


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
