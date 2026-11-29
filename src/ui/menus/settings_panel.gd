class_name SettingsPanel
extends Control

## Panel Pengaturan & Kontrol bergaya Inventory (2 tab: Pengaturan | Kontrol).
## Dipakai bersama oleh PauseMenu (in-game) dan MainMenu.

signal closed

const UiMotion := preload("res://src/ui/fx/ui_motion.gd")

const TAB_SETTINGS := 0
const TAB_CONTROLS := 1

const LABEL_INTENSITY := "Intensitas efek"
const LABEL_SHAKE := "Guncangan layar"
const LABEL_HINTS := "Tampilkan petunjuk"
const LABEL_FULLSCREEN := "Layar penuh"
const LABEL_HIDE_HUD := "Sembunyikan HUD"

var service: SettingsService

var _slider: HSlider
var _shake: CheckBox
var _hints: CheckBox
var _fullscreen: CheckBox
var _hide_hud: CheckBox
var _back_button: Button
var _tabs: TabContainer
var _tab_buttons: Array[Button] = []
var _building: bool = false
var _is_open: bool = false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	if has_node("Ui"):
		_bind_scene_ui()
	else:
		_build()


func _unhandled_input(event: InputEvent) -> void:
	if not is_open():
		return
	if event.is_action_pressed(&"ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
		return
	if _tabs != null and event is InputEventKey and event.pressed and not event.echo:
		var key := (event as InputEventKey).keycode
		if key == KEY_1 or key == KEY_KP_1:
			select_tab(TAB_SETTINGS)
			get_viewport().set_input_as_handled()
		elif key == KEY_2 or key == KEY_KP_2:
			select_tab(TAB_CONTROLS)
			get_viewport().set_input_as_handled()


func setup(p_service: SettingsService) -> void:
	service = p_service
	refresh()


func open(initial_tab: int = TAB_SETTINGS) -> void:
	_is_open = true
	select_tab(initial_tab)
	UiMotion.pop_in(self)
	refresh()
	_focus_active_tab()


func close() -> void:
	if not _is_open:
		return
	_is_open = false
	closed.emit()
	UiMotion.pop_out(self)


func is_open() -> bool:
	return _is_open


func select_tab(index: int) -> void:
	if _tabs == null or _tabs.get_tab_count() == 0:
		return
	var clamped := clampi(index, 0, _tabs.get_tab_count() - 1)
	if _tabs.current_tab != clamped:
		_tabs.current_tab = clamped
	_sync_tab_buttons()


func get_current_tab() -> int:
	return _tabs.current_tab if _tabs != null else TAB_SETTINGS


func refresh() -> void:
	if not _building:
		return
	if service == null:
		service = SettingsService.find_service(self)
	if service == null:
		return
	if _slider != null:
		_slider.value = service.get_juice_intensity()
	if _shake != null:
		_shake.button_pressed = service.is_screenshake_enabled()
	if _hints != null:
		_hints.button_pressed = service.are_hints_enabled()
	if _fullscreen != null:
		_fullscreen.button_pressed = service.is_fullscreen()
	if _hide_hud != null:
		_hide_hud.button_pressed = service.is_hud_hidden()


func get_slider() -> HSlider:
	return _slider


func get_screenshake_toggle() -> CheckBox:
	return _shake


func get_hints_toggle() -> CheckBox:
	return _hints


func get_fullscreen_toggle() -> CheckBox:
	return _fullscreen


func get_hide_hud_toggle() -> CheckBox:
	return _hide_hud


func _bind_scene_ui() -> void:
	_building = true
	var ui := get_node("Ui")
	_tabs = ui.get_node_or_null("%Tabs") as TabContainer
	_bind_tab_buttons(ui.get_node_or_null("%TabButtons") as HBoxContainer)

	_slider = ui.get_node_or_null("%Slider") as HSlider
	_shake = ui.get_node_or_null("%ShakeCheck") as CheckBox
	_hints = ui.get_node_or_null("%HintsCheck") as CheckBox
	_fullscreen = _find_first_checkbox(ui, ["%FullscreenCheck", "%Fullscreen"])
	_hide_hud = _find_first_checkbox(ui, ["%HideHudCheck", "%HideHud"])
	_back_button = ui.get_node_or_null("%BackButton") as Button

	if _slider != null:
		_slider.min_value = SettingsService.JUICE_MIN
		_slider.max_value = SettingsService.JUICE_MAX
		_slider.value_changed.connect(_on_intensity_changed)

	_connect_checkbox(_shake, &"screenshake_enabled")
	_connect_checkbox(_hints, &"hints_enabled")
	_connect_checkbox(_fullscreen, &"fullscreen")
	_connect_checkbox(_hide_hud, &"hide_hud")

	if _back_button != null and not _back_button.pressed.is_connected(close):
		_back_button.pressed.connect(close)


func _bind_tab_buttons(tab_bar: HBoxContainer) -> void:
	_tab_buttons.clear()
	if tab_bar == null:
		return
	for child in tab_bar.get_children():
		var btn := child as Button
		if btn == null:
			continue
		var idx := _tab_buttons.size()
		_tab_buttons.append(btn)
		btn.pressed.connect(_on_tab_button_pressed.bind(idx))
	if _tabs != null and not _tabs.tab_changed.is_connected(_on_tabs_changed):
		_tabs.tab_changed.connect(_on_tabs_changed)
	_sync_tab_buttons()


func _on_tab_button_pressed(idx: int) -> void:
	select_tab(idx)
	_focus_active_tab()


func _on_tabs_changed(_idx: int) -> void:
	_sync_tab_buttons()


func _sync_tab_buttons() -> void:
	var current := get_current_tab()
	for idx in _tab_buttons.size():
		var btn := _tab_buttons[idx]
		if btn != null:
			btn.button_pressed = (idx == current)


func _focus_active_tab() -> void:
	if get_current_tab() == TAB_SETTINGS and _slider != null:
		_slider.grab_focus()
	elif _back_button != null:
		_back_button.grab_focus()


func _find_first_checkbox(root: Node, paths: Array[String]) -> CheckBox:
	for path in paths:
		var node := root.get_node_or_null(path) as CheckBox
		if node != null:
			return node
	return null


func _connect_checkbox(box: CheckBox, setting_key: StringName) -> void:
	if box == null:
		return
	box.toggled.connect(func(pressed: bool) -> void: _set_setting(setting_key, pressed))


func _set_setting(key: StringName, value: Variant) -> void:
	if service != null:
		service.set_value(key, value)


func _on_intensity_changed(value: float) -> void:
	_set_setting(&"juice_intensity", value)


## Fallback UI untuk unit test yang meng-instantiate SettingsPanel.new() tanpa scene.
func _build() -> void:
	_building = true
	var panel := PanelContainer.new()
	panel.name = "Card"
	panel.custom_minimum_size = Vector2(360.0, 0.0)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.10, 0.12, 0.10, 0.96)
	style.border_color = Color(0.85, 0.78, 0.5, 1.0)
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(16.0)
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)

	var box := VBoxContainer.new()
	box.name = "Rows"
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)

	var title := Label.new()
	title.text = "Pengaturan"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 20)
	box.add_child(title)

	var intensity_label := Label.new()
	intensity_label.text = LABEL_INTENSITY
	box.add_child(intensity_label)
	_slider = HSlider.new()
	_slider.min_value = SettingsService.JUICE_MIN
	_slider.max_value = SettingsService.JUICE_MAX
	_slider.step = 0.1
	_slider.value = SettingsService.DEFAULTS[&"juice_intensity"]
	_slider.value_changed.connect(_on_intensity_changed)
	box.add_child(_slider)

	_shake = _add_fallback_checkbox(box, "Shake", LABEL_SHAKE, true, &"screenshake_enabled")
	_hints = _add_fallback_checkbox(box, "Hints", LABEL_HINTS, true, &"hints_enabled")
	_fullscreen = _add_fallback_checkbox(box, "Fullscreen", LABEL_FULLSCREEN, false, &"fullscreen")
	_hide_hud = _add_fallback_checkbox(box, "HideHud", LABEL_HIDE_HUD, false, &"hide_hud")

	var back := Button.new()
	back.text = "Kembali"
	back.pressed.connect(close)
	box.add_child(back)
	_back_button = back


func _add_fallback_checkbox(
	parent: Control, node_name: String, label: String, initial: bool, key: StringName
) -> CheckBox:
	var cb := CheckBox.new()
	cb.name = node_name
	cb.text = label
	cb.button_pressed = initial
	_connect_checkbox(cb, key)
	parent.add_child(cb)
	return cb
