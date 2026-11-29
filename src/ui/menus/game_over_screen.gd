class_name GameOverScreen
extends CanvasLayer

## Layar Game Over permanen setelah seluruh kesempatan respawn habis.
## process_mode ALWAYS supaya tetap aktif saat gameplay di-pause.

signal restart_requested
signal main_menu_requested

const TITLE := "Kalah"
const DETAIL := "Tidak ada kesempatan lagi"
const RESCUE_FAILED_TITLE := "Terlambat"
const RESCUE_FAILED_DETAIL := "Waktu 3 menit habis sebelum suar darurat dinyalakan."
const UiMotion := preload("res://src/ui/fx/ui_motion.gd")
const GAMEOVER_CUTSCENE_PATH := "res://src/ui/menus/gameover_cutscene.tscn"
const GAMEOVER_CONFIG_PATH := "res://src/data/configs/ui/gameover_config.tres"
const GAMEOVER_TIMEOUT_CONFIG_PATH := "res://src/data/configs/ui/gameover_timeout_config.tres"
const ENV_SKIP_GAMEOVER := "GIMERSIA_SKIP_GAMEOVER"

## Memaksa cutscene Game Over tetap diputar saat headless (khusus untuk unit test).
var force_gameover_cutscene_in_headless: bool = false

var _panel: Control
var _title: Label
var _detail: Label
var _restart_button: Button
var _menu_button: Button
var _cutscene_layer: CanvasLayer
var _cutscene: PrologueCutscene
var _active_title: String = TITLE
var _active_detail: String = DETAIL
var _active_config_path: String = GAMEOVER_CONFIG_PATH
var _exiting: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 30
	_bind_scene_ui()
	UiSkin.apply_all(self)
	UiSkin.add_canvas_background(self, &"ui_bg_game_over")
	hide_screen()


# --- API --------------------------------------------------------------------

func show_screen(
	title: String = TITLE,
	detail: String = DETAIL,
	config_path: String = GAMEOVER_CONFIG_PATH
) -> void:
	_active_title = title
	_active_detail = detail
	_active_config_path = config_path
	_refresh_detail()
	if _should_play_gameover_cutscene() and _start_gameover_cutscene():
		return
	_reveal_panel()


func _reveal_panel() -> void:
	_exiting = false
	_set_buttons_disabled(false)
	visible = true
	if _panel != null:
		UiMotion.pop_in(_panel)
	if _restart_button != null:
		_restart_button.grab_focus()


func is_gameover_cutscene_playing() -> bool:
	return _cutscene != null and is_instance_valid(_cutscene)


func get_gameover_cutscene() -> PrologueCutscene:
	return _cutscene if is_instance_valid(_cutscene) else null


func _should_play_gameover_cutscene() -> bool:
	if OS.get_environment(ENV_SKIP_GAMEOVER) == "1":
		return false
	if DisplayServer.get_name() == "headless" and not force_gameover_cutscene_in_headless:
		return false
	if not ResourceLoader.exists(GAMEOVER_CUTSCENE_PATH):
		return false
	if ResourceLoader.exists(_active_config_path):
		var cfg := ResourceLoader.load(_active_config_path) as PrologueConfig
		if cfg != null and (not cfg.enabled or cfg.dev_skip or cfg.slides.is_empty()):
			return false
	return true


func _start_gameover_cutscene() -> bool:
	if is_gameover_cutscene_playing():
		return true
	var packed := ResourceLoader.load(GAMEOVER_CUTSCENE_PATH) as PackedScene
	if packed == null:
		return false
	var cutscene := packed.instantiate() as PrologueCutscene
	if cutscene == null:
		return false
	if _active_config_path != GAMEOVER_CONFIG_PATH and ResourceLoader.exists(_active_config_path):
		var custom_cfg := ResourceLoader.load(_active_config_path) as PrologueConfig
		if custom_cfg != null:
			cutscene.config = custom_cfg
	cutscene.overlay_mode = true
	cutscene.finished.connect(_on_gameover_cutscene_finished, CONNECT_ONE_SHOT)

	_cutscene_layer = CanvasLayer.new()
	_cutscene_layer.name = "GameOverCutsceneLayer"
	_cutscene_layer.layer = 35
	_cutscene_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_cutscene_layer)
	_cutscene_layer.add_child(cutscene)
	_cutscene = cutscene
	return true


func _on_gameover_cutscene_finished(_skipped: bool) -> void:
	if _cutscene_layer != null and is_instance_valid(_cutscene_layer):
		_cutscene_layer.queue_free()
	_cutscene_layer = null
	_cutscene = null
	_reveal_panel()


func show_game_over() -> void:
	show_screen()


func show_rescue_failed() -> void:
	show_screen(RESCUE_FAILED_TITLE, RESCUE_FAILED_DETAIL, GAMEOVER_TIMEOUT_CONFIG_PATH)


## Teks detail lengkap (dipakai tes).
func get_detail_text() -> String:
	return "" if _detail == null else _detail.text


## Fase 5: ringkasan run dari DailyRunStats.
func _refresh_detail() -> void:
	if _title != null:
		_title.text = _active_title
	if _detail != null:
		_detail.text = _active_detail


func hide_screen() -> void:
	if _panel != null:
		UiMotion.pop_out(_panel, func() -> void:
			visible = false
		)
	else:
		visible = false


func is_showing() -> bool:
	return visible and _panel != null and _panel.visible


# --- Internal ---------------------------------------------------------------

func _bind_scene_ui() -> void:
	_panel = get_node_or_null("Panel") as Control
	_title = get_node_or_null("%Title") as Label
	_detail = get_node_or_null("%Detail") as Label
	_restart_button = get_node_or_null("%RestartButton") as Button
	_menu_button = get_node_or_null("%MenuButton") as Button
	if _restart_button != null and not _restart_button.pressed.is_connected(_on_restart_pressed):
		_restart_button.pressed.connect(_on_restart_pressed)
	if _menu_button != null and not _menu_button.pressed.is_connected(_on_menu_pressed):
		_menu_button.pressed.connect(_on_menu_pressed)


func _set_buttons_disabled(disabled: bool) -> void:
	if _restart_button != null:
		_restart_button.disabled = disabled
	if _menu_button != null:
		_menu_button.disabled = disabled


func _on_restart_pressed() -> void:
	if _exiting:
		return
	_exiting = true
	_set_buttons_disabled(true)
	UiMotion.pop_out(_panel, func() -> void:
		restart_requested.emit()
	)


func _on_menu_pressed() -> void:
	if _exiting:
		return
	_exiting = true
	_set_buttons_disabled(true)
	UiMotion.pop_out(_panel, func() -> void:
		main_menu_requested.emit()
	)
