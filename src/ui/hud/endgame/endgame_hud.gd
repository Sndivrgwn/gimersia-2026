class_name EndgameHUD
extends CanvasLayer

## HUD endgame: banner Hari 7 / rescue, panah ke Beacon, dan panel Victory.
## Read-only: semua state datang dari EndgameController.

signal restart_requested
signal main_menu_requested

const ARROW_FORMAT := "%s  Beacon %d px"
const VICTORY_TITLE := "SELAMAT!"
const VICTORY_DETAIL := "Suar darurat menyala. Kapal penyelamat menemukanmu."
const ENDING_CUTSCENE_PATH := "res://src/ui/menus/ending_cutscene.tscn"
const ENDING_CONFIG_PATH := "res://src/data/configs/ui/ending_config.tres"
const ENV_SKIP_ENDING := "GIMERSIA_SKIP_ENDING"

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


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 25
	_build()
	UiSkin.apply_all(self)
	UiSkin.add_canvas_background(self, &"ui_bg_victory")
	_controller = get_tree().get_first_node_in_group(&"endgame_controller") as EndgameController
	if _controller != null:
		_controller.banner_shown.connect(_on_banner_shown)
		_controller.rescue_ready.connect(_on_rescue_ready)
		_controller.victory.connect(_on_victory)


func _process(delta: float) -> void:
	_tick_banner(delta)
	_tick_arrow()


# --- API --------------------------------------------------------------------

func get_banner_text() -> String:
	return _banner.text if _banner != null else ""


func is_victory_visible() -> bool:
	return _victory_panel != null and _victory_panel.visible


func is_ending_cutscene_playing() -> bool:
	return _ending_cutscene != null and is_instance_valid(_ending_cutscene)


func get_ending_cutscene() -> PrologueCutscene:
	return _ending_cutscene if is_instance_valid(_ending_cutscene) else null


## Teks panel Victory lengkap (dipakai tes).
func get_victory_text() -> String:
	return "" if _victory_detail == null else _victory_detail.text


# --- Internal ---------------------------------------------------------------

func _build() -> void:
	_banner = Label.new()
	_banner.name = "Banner"
	_banner.position = Vector2(0, 44)
	_banner.size = Vector2(1152, 40)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.add_theme_font_size_override("font_size", 16)
	_banner.add_theme_color_override("font_color", Color(1.0, 0.9, 0.55, 1.0))
	_banner.visible = false
	add_child(_banner)

	_arrow = Label.new()
	_arrow.name = "Arrow"
	_arrow.position = Vector2(0, 620)
	_arrow.size = Vector2(1152, 24)
	_arrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_arrow.add_theme_font_size_override("font_size", 15)
	_arrow.add_theme_color_override("font_color", Color(0.7, 0.95, 1.0, 1.0))
	_arrow.visible = false
	add_child(_arrow)

	_victory_panel = PanelContainer.new()
	_victory_panel.name = "Victory"
	_victory_panel.set_anchors_preset(Control.PRESET_CENTER)
	_victory_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_victory_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_victory_panel.custom_minimum_size = Vector2(440, 310)
	var v_tex := "res://assets/textures/ui/02_panel/panel_walnut_stitched.png"
	if ResourceLoader.exists(v_tex):
		var vbox_style := StyleBoxTexture.new()
		vbox_style.texture = load(v_tex) as Texture2D
		vbox_style.texture_margin_left = 24.0
		vbox_style.texture_margin_top = 24.0
		vbox_style.texture_margin_right = 24.0
		vbox_style.texture_margin_bottom = 24.0
		vbox_style.content_margin_left = 26.0
		vbox_style.content_margin_top = 22.0
		vbox_style.content_margin_right = 26.0
		vbox_style.content_margin_bottom = 22.0
		_victory_panel.add_theme_stylebox_override("panel", vbox_style)
	_victory_panel.visible = false
	add_child(_victory_panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	_victory_panel.add_child(column)

	var title := Label.new()
	title.text = VICTORY_TITLE
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	column.add_child(title)

	var detail := Label.new()
	detail.text = VICTORY_DETAIL
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.custom_minimum_size = Vector2(320, 40)
	column.add_child(detail)
	_victory_detail = detail

	_restart_button = Button.new()
	_restart_button.name = "RestartButton"
	_restart_button.text = "Mulai Baru"
	_restart_button.pressed.connect(_on_restart_pressed)
	column.add_child(_restart_button)

	_menu_button = Button.new()
	_menu_button.name = "MenuButton"
	_menu_button.text = "Menu Utama"
	_menu_button.pressed.connect(_on_menu_pressed)
	column.add_child(_menu_button)


func _on_restart_pressed() -> void:
	restart_requested.emit()


func _on_menu_pressed() -> void:
	main_menu_requested.emit()


func _on_banner_shown(text: String) -> void:
	_banner.text = text
	_banner.visible = true
	_banner_timer = 12.0


func _on_rescue_ready() -> void:
	_arrow.visible = true


func _on_victory() -> void:
	if _banner != null:
		_banner.visible = false
	if _arrow != null:
		_arrow.visible = false
	if _victory_detail != null:
		# Fase 5: ringkasan run ikut ditampilkan di panel Victory.
		_victory_detail.text = VICTORY_DETAIL + _rescue_time_line() + RunSummary.block_for(self)
	if _should_play_ending_cutscene() and _start_ending_cutscene():
		return
	_show_victory_panel()


func _show_victory_panel() -> void:
	_victory_panel.visible = true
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
	if not _banner.visible:
		return
	_banner_timer -= delta
	if _banner_timer <= 0.0:
		_banner.visible = false


func _tick_arrow() -> void:
	if _controller == null or not _controller.is_rescue_active():
		_arrow.visible = false
		return
	_arrow.visible = true
	var direction := _controller.get_beacon_direction()
	_arrow.text = ARROW_FORMAT % [Dir4.glyph(direction), int(round(_controller.get_beacon_distance()))]
