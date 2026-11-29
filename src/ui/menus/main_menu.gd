extends Control

## Menu utama memakai latar dan tombol dari assets/textures/ui lewat
## src/ui/theme/ui_theme.tres (StyleBoxTexture 9-slice + font Nunito).
const SETTINGS_SCENE_PATH := "res://src/ui/menus/settings_panel.tscn"

## Menu utama: scene ini ADALAH `run/main_scene`; juga dibuka dari DeathScreen /
## RunController. Pulau dipreload di latar belakang sejak `_ready`.
##
## "MULAI"   : restart siklus hari lalu pindah ke island.tscn (preload digenapkan).
## "KONTROL" : overlay berisi daftar kontrol (HelpPanel.HELP_LINES).
## "KREDIT"  : overlay berisi kredit.
## "KELUAR"  : menutup aplikasi.

const GAME_SCENE := "res://scenes/main/main.tscn"
const PROLOGUE_SCENE := "res://src/ui/menus/prologue_cutscene.tscn"

const CREDIT_LINES: Array[String] = [
	"Dirancang dan dikembangkan oleh RTRW Studio.",
	"Dibuat dengan Godot Engine 4.",
	"Font Nunito oleh Vernon Adams dkk. — SIL Open Font License 1.1.",
	"Font Fredoka oleh Milena Brandao — SIL Open Font License 1.1.",
	"Terima kasih sudah bermain.",
]

const DIM_ALPHA := 0.55
const OVERLAY_TIME := 0.18
const OVERLAY_SCALE := 0.94
const FADE_TIME := 0.22
## Mulai game: transisi ke warna espresso hangat lalu dibuka iris wipe di pulau.
const START_FADE_TIME := 0.30
const QUIT_FADE_TIME := 0.28
const EXIT_FADE_DELAY := 0.06
const ENTER_BG_COLOR := Color(0.122, 0.082, 0.063, 1.0)
const EnterTransition := preload("res://src/ui/fx/enter_transition.gd")

@onready var _start_button: Button = %StartButton
@onready var _controls_button: Button = %ControlsButton
@onready var _credits_button: Button = %CreditsButton
@onready var _quit_button: Button = %QuitButton
@onready var _version_label: Label = %VersionLabel
@onready var _info_overlay: Control = %InfoOverlay
@onready var _info_dim: ColorRect = _info_overlay.get_node("Dim")
@onready var _info_card: Control = _info_overlay.get_node("Center/Card")
@onready var _info_title: Label = %InfoTitleLabel
@onready var _info_text: Label = %InfoTextLabel
@onready var _info_back: Button = %InfoBackButton
@onready var _screen_fade: ColorRect = %ScreenFade
@onready var _animator: MainMenuAnimator = get_node_or_null("MenuAnimator") as MainMenuAnimator

var _overlay_tween: Tween
var _screen_tween: Tween
var _exit_tween: Tween
var _loading_tween: Tween
var _starting := false
## True selama permintaan muat-pulau di latar belakang masih hidup.
var _game_preloading := false
var _loading_scene := false
var _fade_done := false
var _loading_box: VBoxContainer
var _loading_bar: ProgressBar
var _loading_label: Label
var _continue_button: Button
var _continuing_save := false
var _going_to_prologue := false
var _settings_panel: SettingsPanel


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var clock := get_node_or_null("/root/DayNightManager")
	if clock != null and clock.has_method(&"set_time_scale"):
		clock.set_time_scale(0.0)
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null:
		if audio.has_method(&"stop_ambience"):
			audio.call(&"stop_ambience")
		if audio.has_method(&"stop_all_loops"):
			audio.call(&"stop_all_loops")
		if audio.has_method(&"play_music"):
			audio.call(&"play_music", &"music_menu", -5.0)
	_info_overlay.visible = false
	_recenter_pivot()
	_info_card.resized.connect(_recenter_pivot)

	_start_button.pressed.connect(_start_game)
	_controls_button.pressed.connect(_show_controls)
	_credits_button.pressed.connect(_show_credits)
	_info_back.pressed.connect(close_info)
	_quit_button.pressed.connect(_quit)
	_version_label.text = _version_text()
	_ensure_settings_ui()
	_ensure_continue_button()
	_build_loading_ui()

	# Layar sempat gelap lalu memudar masuk saat menu dibuka.
	# Preload pulau dimulai setelah fade masuk selesai agar quit cepat atau
	# smoke test tidak memotong worker thread ResourceLoader di tengah jalan.
	_screen_fade.color = ENTER_BG_COLOR
	_screen_fade.visible = true
	_screen_fade.modulate.a = 1.0
	_fade_screen_to(0.0, FADE_TIME, _on_intro_fade_done)
	if _continue_button != null:
		_continue_button.grab_focus()
	else:
		_start_button.grab_focus()


func _process(delta: float) -> void:
	if not _loading_scene:
		return
	var progress: Array = []
	var status := ResourceLoader.load_threaded_get_status(GAME_SCENE, progress)
	var target := 100.0
	if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS and not progress.is_empty():
		target = clampf(float(progress[0]) * 100.0, 5.0, 95.0)
	elif status == ResourceLoader.THREAD_LOAD_LOADED:
		target = 100.0
	elif status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		_loading_scene = false
		_finish_enter_game(null)
		return

	if _loading_bar != null:
		_loading_bar.value = move_toward(_loading_bar.value, target, delta * 260.0)

	if status == ResourceLoader.THREAD_LOAD_LOADED and _fade_done and (_loading_bar == null or _loading_bar.value >= 99.5):
		_loading_scene = false
		var scene := ResourceLoader.load_threaded_get(GAME_SCENE) as PackedScene
		_finish_enter_game(scene)


# --- API --------------------------------------------------------------------

## Overlay informasi dipakai bersama oleh "Kontrol" dan "Kredit".
func open_info(title: String, lines: Array[String]) -> void:
	if _starting:
		return
	_info_title.text = title
	var controls_list := _info_overlay.find_child("InfoControlsList", true, false) as Control
	var credits_list := _info_overlay.find_child("InfoCreditsList", true, false) as Control
	var is_controls := title == "Pengaturan" and controls_list != null
	var is_credits := title == "Kredit" and credits_list != null
	_info_title.theme_type_variation = &"KontrolTitleLabel"
	if controls_list != null:
		controls_list.visible = is_controls
	if credits_list != null:
		credits_list.visible = is_credits
	_info_text.visible = not is_controls and not is_credits
	if _info_text.visible:
		_info_text.text = "\n".join(PackedStringArray(lines))
	_info_overlay.visible = true

	_kill(_overlay_tween)
	_info_dim.color.a = 0.0
	_info_card.modulate.a = 0.0
	_info_card.scale = Vector2(OVERLAY_SCALE, OVERLAY_SCALE)
	_overlay_tween = create_tween().set_parallel(true)
	_overlay_tween.tween_property(_info_dim, "color:a", DIM_ALPHA, OVERLAY_TIME)
	_overlay_tween.tween_property(_info_card, "modulate:a", 1.0, OVERLAY_TIME)
	(
		_overlay_tween
		.tween_property(_info_card, "scale", Vector2.ONE, OVERLAY_TIME + 0.08)
		.set_trans(Tween.TRANS_QUAD)
		.set_ease(Tween.EASE_OUT)
	)
	_info_back.grab_focus()


func close_info() -> void:
	if not _info_overlay.visible:
		return
	_kill(_overlay_tween)
	_overlay_tween = create_tween().set_parallel(true)
	_overlay_tween.tween_property(_info_dim, "color:a", 0.0, OVERLAY_TIME * 0.8)
	_overlay_tween.tween_property(_info_card, "modulate:a", 0.0, OVERLAY_TIME * 0.8)
	_overlay_tween.tween_property(_info_card, "scale", Vector2(0.97, 0.97), OVERLAY_TIME * 0.8)
	_overlay_tween.chain().tween_callback(_hide_info)
	if not _starting:
		_start_button.grab_focus()


## Mission 7: panel pengaturan dipakai ulang di menu utama.
func _ensure_settings_ui() -> void:
	var service := get_node_or_null("SettingsService") as SettingsService
	if service == null:
		service = SettingsService.new()
		service.name = "SettingsService"
		add_child(service)
	var panel := get_node_or_null("SettingsPanel") as SettingsPanel
	if panel == null:
		var settings_scene := load(SETTINGS_SCENE_PATH) as PackedScene
		panel = settings_scene.instantiate() as SettingsPanel
		panel.name = "SettingsPanel"
		add_child(panel)
	panel.setup(service)
	_settings_panel = panel
	var settings_btn := find_child("SettingsButton", true, false) as Button
	var open_settings := _open_settings.bind(SettingsPanel.TAB_SETTINGS)
	if settings_btn != null and not settings_btn.pressed.is_connected(open_settings):
		settings_btn.pressed.connect(open_settings)
	if not panel.closed.is_connected(_on_settings_closed):
		panel.closed.connect(_on_settings_closed)


func _open_settings(initial_tab: int = SettingsPanel.TAB_SETTINGS) -> void:
	if _starting:
		return
	if _settings_panel == null:
		_ensure_settings_ui()
	if _settings_panel != null:
		_settings_panel.open(initial_tab)


func _on_settings_closed() -> void:
	if _starting:
		return
	if _continue_button != null:
		_continue_button.grab_focus()
	elif _start_button != null:
		_start_button.grab_focus()


# --- Internal ---------------------------------------------------------------

## Versi diambil dari ProjectSettings supaya label dan project.godot tidak
## pernah berbeda angka.
func _version_text() -> String:
	var version := str(ProjectSettings.get_setting("application/config/version", "1.0.0"))
	if version.begins_with("v") or version.begins_with("V"):
		return version
	return "v%s" % version


func _unhandled_input(event: InputEvent) -> void:
	if _starting:
		get_viewport().set_input_as_handled()
		return
	if _info_overlay.visible and event.is_action_pressed(&"ui_cancel"):
		close_info()
		get_viewport().set_input_as_handled()


func _show_controls() -> void:
	if _settings_panel != null:
		_open_settings(SettingsPanel.TAB_SETTINGS)
		return
	open_info("Kontrol", HelpPanel.HELP_LINES)


func _show_credits() -> void:
	open_info("Kredit", CREDIT_LINES)


func _ensure_continue_button() -> void:
	if not SaveService.has_save():
		return
	var parent := _start_button.get_parent()
	if parent == null:
		return
	var summary := SaveService.read_summary()
	var day := int(summary.get("day", 1))
	_continue_button = Button.new()
	_continue_button.name = "ContinueButton"
	_continue_button.text = "Lanjutkan (Hari %d)" % day
	_continue_button.theme_type_variation = &"PrimaryButton"
	_continue_button.custom_minimum_size = _start_button.custom_minimum_size
	_continue_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_start_button.theme_type_variation = &"SecondaryButton"
	_continue_button.pressed.connect(_continue_game)
	parent.add_child(_continue_button)
	parent.move_child(_continue_button, _start_button.get_index())


func _continue_game() -> void:
	if _starting:
		return
	_continuing_save = true
	SaveService.request_load_on_next_island()
	_begin_enter_game(_continue_button)


func _start_game() -> void:
	if _starting:
		return
	_continuing_save = false
	SaveService.cancel_pending_load()
	if _should_play_prologue():
		_begin_enter_prologue(_start_button)
		return
	_begin_enter_game(_start_button)


func _should_play_prologue() -> bool:
	if OS.get_environment(PrologueCutscene.ENV_SKIP) == "1":
		return false
	if not ResourceLoader.exists(PROLOGUE_SCENE):
		return false
	if not ResourceLoader.exists(PrologueCutscene.DEFAULT_CONFIG_PATH):
		return true
	var cfg := ResourceLoader.load(PrologueCutscene.DEFAULT_CONFIG_PATH) as PrologueConfig
	if cfg == null:
		return true
	return cfg.enabled and not cfg.dev_skip and not cfg.slides.is_empty()


func _begin_enter_prologue(trigger_button: Button = null) -> void:
	_starting = true
	_going_to_prologue = true
	_start_game_preload()
	_animate_exit_progress(START_FADE_TIME, "Memuat prolog...")
	_play_exit_sequence(
		MainMenuAnimator.ExitStyle.PROLOGUE,
		trigger_button,
		START_FADE_TIME,
		_finish_enter_prologue
	)


func _finish_enter_prologue() -> void:
	var tree := get_tree()
	if tree == null:
		return
	tree.change_scene_to_file(PROLOGUE_SCENE)


func _begin_enter_game(trigger_button: Button = null) -> void:
	_starting = true
	_fade_done = false
	_loading_scene = true
	_start_game_preload()
	_show_loading_box()
	_play_exit_sequence(
		MainMenuAnimator.ExitStyle.ENTER_GAME,
		trigger_button,
		START_FADE_TIME,
		func() -> void: _fade_done = true
	)


## Konfigurasi iris tinggal di `EnterTransition` supaya sama dengan "Coba Lagi".
func _mount_enter_iris() -> IrisOverlay:
	return EnterTransition.mount(get_tree())


func _finish_enter_game(scene: PackedScene) -> void:
	var clock := get_node_or_null("/root/DayNightManager")
	if not _continuing_save and clock != null and clock.has_method(&"restart"):
		clock.restart()
	var tree := get_tree()
	if tree == null:
		return
	var overlay := _mount_enter_iris()
	if scene != null:
		_game_preloading = false
		tree.change_scene_to_packed(scene)
	else:
		tree.change_scene_to_file(GAME_SCENE)
	if overlay != null:
		overlay.start_after_next_frame()


# --- Preload pulau ----------------------------------------------------------

## Pulau memuat ~200 skrip; kompilasinya puluhan detik di mesin lambat. Mulai
## permintaan di latar belakang saat menu tampil, jadi sebagian besar biaya itu
## habis selagi pemain masih di menu.
func _start_game_preload() -> void:
	if _game_preloading or ResourceLoader.load_threaded_request(GAME_SCENE) == OK:
		_game_preloading = true


## True bila pulau sudah siap dipasang tanpa menunggu sama sekali.
func is_game_preloaded() -> bool:
	return _game_preloading and ResourceLoader.load_threaded_get_status(GAME_SCENE) == ResourceLoader.THREAD_LOAD_LOADED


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


func _show_loading_box(label_text: String = "Memuat pulau...") -> void:
	if _loading_box == null:
		return
	_kill(_loading_tween)
	if _loading_label != null:
		_loading_label.text = label_text
	_loading_box.visible = true
	_loading_box.z_index = 10
	_loading_box.modulate.a = 0.0
	_loading_bar.value = 10.0
	_loading_tween = create_tween()
	_loading_tween.tween_interval(0.06)
	_loading_tween.tween_property(_loading_box, "modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_SINE)


func _animate_exit_progress(duration: float, label_text: String) -> void:
	_show_loading_box(label_text)
	if _loading_bar == null:
		return
	var bar_tween := create_tween()
	bar_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	bar_tween.tween_property(_loading_bar, "value", 100.0, maxf(duration, 0.12)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _quit() -> void:
	if _starting:
		return
	_starting = true
	_animate_exit_progress(QUIT_FADE_TIME, "Menutup permainan...")
	_play_exit_sequence(
		MainMenuAnimator.ExitStyle.QUIT,
		_quit_button,
		QUIT_FADE_TIME,
		_finish_quit
	)


func _finish_quit() -> void:
	var tree := get_tree()
	if tree != null:
		tree.quit()


# --- Animasi ----------------------------------------------------------------

func _play_exit_sequence(
	style: MainMenuAnimator.ExitStyle,
	trigger_button: Button,
	fade_time: float,
	on_fade_done: Callable
) -> void:
	_lock_ui_for_exit()
	_screen_fade.color = ENTER_BG_COLOR

	if _animator != null:
		_animator.play_exit_animation(style, trigger_button)
	else:
		_animate_fallback_exit_ui(style, trigger_button)

	_fade_screen_to(1.0, fade_time, on_fade_done, EXIT_FADE_DELAY)


func _lock_ui_for_exit() -> void:
	# Blokir semua klik mouse tanpa menambah node baru karena ScreenFade berada paling atas.
	_screen_fade.visible = true
	_screen_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	var focused := get_viewport().gui_get_focus_owner()
	if focused != null:
		focused.release_focus()
	if _info_overlay.visible:
		_hide_info()


## Fallback untuk scene main_menu.tscn yang tidak memakai node MenuAnimator.
func _animate_fallback_exit_ui(style: MainMenuAnimator.ExitStyle, trigger_button: Button) -> void:
	_kill(_exit_tween)
	var is_quit := style == MainMenuAnimator.ExitStyle.QUIT
	var ui_time := 0.22 if is_quit else 0.26
	var title_block := get_node_or_null("TitleBlock") as Control
	var menu_card := get_node_or_null("MenuCard") as Control
	var background := get_node_or_null("Background") as Control

	_exit_tween = create_tween().set_parallel(true)
	if trigger_button != null and is_instance_valid(trigger_button):
		trigger_button.pivot_offset = trigger_button.size * 0.5
		(
			_exit_tween
			.tween_property(trigger_button, "scale", Vector2(0.96, 0.96), 0.07)
			.set_trans(Tween.TRANS_QUAD)
			.set_ease(Tween.EASE_OUT)
		)
	if title_block != null:
		title_block.pivot_offset = title_block.size * 0.5
		_exit_tween.tween_property(title_block, "modulate:a", 0.0, ui_time * 0.9).set_trans(Tween.TRANS_SINE)
		(
			_exit_tween
			.tween_property(title_block, "position:y", title_block.position.y + (10.0 if is_quit else -20.0), ui_time)
			.set_trans(Tween.TRANS_CUBIC)
			.set_ease(Tween.EASE_IN)
		)
	if menu_card != null:
		menu_card.pivot_offset = menu_card.size * 0.5
		var delay := 0.0 if is_quit else 0.03
		_exit_tween.tween_property(menu_card, "modulate:a", 0.0, ui_time * 0.9).set_delay(delay).set_trans(Tween.TRANS_SINE)
		(
			_exit_tween
			.tween_property(menu_card, "position:y", menu_card.position.y + (16.0 if is_quit else 24.0), ui_time)
			.set_delay(delay)
			.set_trans(Tween.TRANS_CUBIC)
			.set_ease(Tween.EASE_IN)
		)
		(
			_exit_tween
			.tween_property(menu_card, "scale", Vector2(0.98, 0.98) if is_quit else Vector2(0.95, 0.95), ui_time)
			.set_delay(delay)
			.set_trans(Tween.TRANS_CUBIC)
			.set_ease(Tween.EASE_IN)
		)
	if _version_label != null:
		_exit_tween.tween_property(_version_label, "modulate:a", 0.0, 0.16).set_trans(Tween.TRANS_SINE)
	if not is_quit and background != null:
		background.pivot_offset = background.size * 0.5
		(
			_exit_tween
			.tween_property(background, "scale", Vector2(1.04, 1.04), 0.36)
			.set_trans(Tween.TRANS_CUBIC)
			.set_ease(Tween.EASE_IN_OUT)
		)


func _recenter_pivot() -> void:
	_info_card.pivot_offset = _info_card.size * 0.5


func _hide_info() -> void:
	_info_overlay.visible = false
	_info_card.scale = Vector2.ONE
	_info_card.modulate.a = 1.0
	_info_dim.color.a = DIM_ALPHA


func _fade_screen_to(alpha: float, time: float, on_done: Callable = Callable(), delay: float = 0.0) -> void:
	_kill(_screen_tween)
	_screen_fade.visible = true
	_screen_tween = create_tween()
	if delay > 0.0:
		_screen_tween.tween_interval(delay)
	_screen_tween.tween_property(_screen_fade, "modulate:a", alpha, time).set_trans(Tween.TRANS_SINE)
	if on_done.is_valid():
		_screen_tween.tween_callback(on_done)


func _on_intro_fade_done() -> void:
	_hide_screen_fade()
	_start_game_preload()


func _hide_screen_fade() -> void:
	_screen_fade.visible = false
	_screen_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _exit_tree() -> void:
	_kill(_overlay_tween)
	_kill(_screen_tween)
	_kill(_exit_tween)
	_kill(_loading_tween)
	_drain_game_preload()


func _drain_game_preload() -> void:
	if not _game_preloading:
		return
	_game_preloading = false
	if _going_to_prologue:
		return
	# Hanya ambil bila sudah selesai dimuat (non-blocking); jangan panggil
	# load_threaded_get saat IN_PROGRESS di _exit_tree karena bisa deadlock.
	if ResourceLoader.load_threaded_get_status(GAME_SCENE) == ResourceLoader.THREAD_LOAD_LOADED:
		var _discarded := ResourceLoader.load_threaded_get(GAME_SCENE)


func _kill(tween: Tween) -> void:
	if tween != null and tween.is_valid():
		tween.kill()
