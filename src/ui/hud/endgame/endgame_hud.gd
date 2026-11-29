class_name EndgameHUD
extends CanvasLayer

## HUD endgame: banner Hari 7 / rescue, panah ke Beacon, dan panel Victory.
## Read-only: semua state datang dari EndgameController.

signal restart_requested
signal main_menu_requested

const ARROW_FORMAT := "%s  Beacon %d px"
const ARROW_TIMER_FORMAT := "%s  Beacon %d px  (%02d:%02d)"
const VICTORY_TITLE := "Kapal penyelamat menemukanmu"
const VICTORY_DETAIL := "Suar darurat menyala. Kapal penyelamat menemukanmu."
const ENDING_CUTSCENE_PATH := "res://src/ui/menus/ending_cutscene.tscn"
const ENDING_CONFIG_PATH := "res://src/data/configs/ui/ending_config.tres"
const ENV_SKIP_ENDING := "GIMERSIA_SKIP_ENDING"
const UiMotion := preload("res://src/ui/fx/ui_motion.gd")

## Memaksa cutscene ending tetap diputar saat headless (khusus untuk unit test).
var force_ending_cutscene_in_headless: bool = false

var _banner: Label
var _arrow: Label
var _victory_panel: PanelContainer
## Mission 12: baris "Diselamatkan Hari N pukul HH:MM".
var _victory_detail: Label
var _restart_button: Button
var _menu_button: Button
var _controller: EndgameController
var _banner_timer: float = 0.0
var _ending_layer: CanvasLayer
var _ending_cutscene: PrologueCutscene
var _banner_text: String = ""
var _victory_visible: bool = false
var _victory_text: String = ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 25
	_bind_scene_ui()
	UiSkin.apply_all(self)
	UiSkin.add_canvas_background(self, &"ui_bg_victory")
	_controller = get_tree().get_first_node_in_group(&"endgame_controller") as EndgameController
	if _controller != null:
		_controller.banner_shown.connect(_on_banner_shown)
		_controller.rescue_ready.connect(_on_rescue_ready)
		_controller.rescue_failed.connect(_on_rescue_failed)
		_controller.victory.connect(_on_victory)


func _bind_scene_ui() -> void:
	_banner = get_node_or_null("%Banner") as Label
	_arrow = get_node_or_null("%Arrow") as Label
	_victory_panel = get_node_or_null("%Victory") as PanelContainer
	_victory_detail = get_node_or_null("%VictoryDetail") as Label
	_restart_button = get_node_or_null("%RestartButton") as Button
	_menu_button = get_node_or_null("%MenuButton") as Button
	if _restart_button != null and not _restart_button.pressed.is_connected(_on_restart_pressed):
		_restart_button.pressed.connect(_on_restart_pressed)
	if _menu_button != null and not _menu_button.pressed.is_connected(_on_menu_pressed):
		_menu_button.pressed.connect(_on_menu_pressed)


func _process(delta: float) -> void:
	_tick_banner(delta)
	_tick_arrow()


# --- API --------------------------------------------------------------------

func get_banner_text() -> String:
	return _banner.text if _banner != null else _banner_text


func is_victory_visible() -> bool:
	return _victory_panel.visible if _victory_panel != null else _victory_visible


func is_ending_cutscene_playing() -> bool:
	return _ending_cutscene != null and is_instance_valid(_ending_cutscene)


func get_ending_cutscene() -> PrologueCutscene:
	return _ending_cutscene if is_instance_valid(_ending_cutscene) else null


## Teks panel Victory lengkap (dipakai tes).
func get_victory_text() -> String:
	return _victory_text if _victory_detail == null else _victory_detail.text


# --- Internal ---------------------------------------------------------------


func _on_restart_pressed() -> void:
	restart_requested.emit()


func _on_menu_pressed() -> void:
	main_menu_requested.emit()


func _on_banner_shown(text: String) -> void:
	_banner_text = text
	if _banner != null:
		_banner.text = text
		_banner.visible = true
	_banner_timer = 12.0


func _on_rescue_ready() -> void:
	if _arrow != null:
		_arrow.visible = true


func _on_rescue_failed() -> void:
	if _banner != null:
		_banner.visible = false
	if _arrow != null:
		_arrow.visible = false


func _on_victory() -> void:
	if _banner != null:
		_banner.visible = false
	if _arrow != null:
		_arrow.visible = false
	_victory_text = VICTORY_TITLE
	if _victory_detail != null:
		_victory_detail.text = ""
		_victory_detail.visible = false
	if _should_play_ending_cutscene() and _start_ending_cutscene():
		return
	_show_victory_panel()


func _show_victory_panel() -> void:
	_victory_visible = true
	var time_line := _rescue_time_line()
	if _victory_detail != null and not time_line.is_empty():
		_victory_detail.text = time_line
		_victory_detail.visible = true
	UiMotion.pop_in(_victory_panel)
	if _restart_button != null:
		_restart_button.grab_focus()


func _should_play_ending_cutscene() -> bool:
	if OS.get_environment(ENV_SKIP_ENDING) == "1":
		return false
	if DisplayServer.get_name() == "headless" and not force_ending_cutscene_in_headless:
		return false
	if not ResourceLoader.exists(ENDING_CUTSCENE_PATH):
		return false
	if ResourceLoader.exists(ENDING_CONFIG_PATH):
		var cfg := ResourceLoader.load(ENDING_CONFIG_PATH) as PrologueConfig
		if cfg != null and (not cfg.enabled or cfg.dev_skip or cfg.slides.is_empty()):
			return false
	return true


func _start_ending_cutscene() -> bool:
	if is_ending_cutscene_playing():
		return true
	var packed := ResourceLoader.load(ENDING_CUTSCENE_PATH) as PackedScene
	if packed == null:
		return false
	var cutscene := packed.instantiate() as PrologueCutscene
	if cutscene == null:
		return false
	cutscene.overlay_mode = true
	cutscene.finished.connect(_on_ending_cutscene_finished, CONNECT_ONE_SHOT)

	_ending_layer = CanvasLayer.new()
	_ending_layer.name = "EndingCutsceneLayer"
	_ending_layer.layer = 35
	_ending_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_ending_layer)
	_ending_layer.add_child(cutscene)
	_ending_cutscene = cutscene
	return true


func _on_ending_cutscene_finished(_skipped: bool) -> void:
	if _ending_layer != null and is_instance_valid(_ending_layer):
		_ending_layer.queue_free()
	_ending_layer = null
	_ending_cutscene = null
	_show_victory_panel()


## Mission 12: "Diselamatkan Hari 7 pukul 06:00" bila jam tersedia.
func _rescue_time_line() -> String:
	var clock := get_node_or_null("/root/DayNightManager")
	if clock == null or not clock.has_method(&"get_clock_text"):
		return ""
	return "\nDiselamatkan Hari %d pukul %s" % [int(clock.get_current_day()), clock.get_clock_text()]


func _tick_banner(delta: float) -> void:
	if _banner == null or not _banner.visible:
		return
	_banner_timer -= delta
	if _banner_timer <= 0.0:
		_banner.visible = false


func _tick_arrow() -> void:
	if _arrow == null:
		return
	if _controller == null or not _controller.is_rescue_active():
		_arrow.visible = false
		return
	_arrow.visible = true
	var direction := _controller.get_beacon_direction()
	var distance := int(round(_controller.get_beacon_distance()))
	if _controller.is_rescue_timer_active():
		var rem := int(ceilf(maxf(_controller.get_rescue_time_remaining(), 0.0)))
		@warning_ignore("integer_division")
		_arrow.text = ARROW_TIMER_FORMAT % [Dir4.glyph(direction), distance, rem / 60, rem % 60]
	else:
		_arrow.text = ARROW_FORMAT % [Dir4.glyph(direction), distance]
