class_name PauseMenu
extends CanvasLayer

## Mission 7: pause dengan guard. Panel sendiri boleh _unhandled_input untuk toggle.

signal paused
signal resumed
signal settings_requested
signal help_requested
signal main_menu_requested

enum ExitStyle {
	RESUME,
	MAIN_MENU,
}

@export var clock: Node
## Node yang menahan pause saat sedang tampil (HUD/panel).
var blockers: Array[Node] = []

const TITLE_TEXT := "JEDA"
const HINT_TEXT := "Esc / P: lanjut"
const ESC_HINT_TEXT := "Esc: Jeda"
const PANEL_SIZE := Vector2(320.0, 260.0)
const PANEL_COLOR := Color(0.10, 0.12, 0.10, 0.96)
const DIM_BASE_COLOR := Color(0.122, 0.078, 0.055, 1.0)
const ENTER_BG_COLOR := Color(0.122, 0.082, 0.063, 1.0)
const DIM_ALPHA := 0.55

const OPEN_UI_TIME := 0.22
const OPEN_OFFSET_Y := 12.0
const PRESS_TIME := 0.07
const PRESS_SCALE := Vector2(0.96, 0.96)

const RESUME_UI_TIME := 0.18
const RESUME_OFFSET_Y := 16.0

const EXIT_UI_TIME := 0.26
const EXIT_OFFSET_Y := 24.0
const EXIT_CARD_DELAY := 0.03
const EXIT_FADE_DELAY := 0.06
const EXIT_FADE_TIME := 0.30
const EXIT_CARD_SCALE := Vector2(0.95, 0.95)

var _previous_scale: float = 1.0
var _paused_by_menu: bool = false
var _closing: bool = false
var _exiting_to_menu: bool = false

var _dim: Control
var _dim_base_color: Color = DIM_BASE_COLOR
var _center: Control
var _panel: Control
var _panel_rest_y: float = 0.0
var _has_panel_rest_y: bool = false

var _settings_service: SettingsService
var _settings_panel: Node
var _help_panel: Node
var _esc_hint: Label
var _resume_button: Button
var _menu_button: Button
var _menu_buttons: Array[Button] = []

var _button_tweens: Dictionary = {}
var _panel_tween: Tween
var _dim_tween: Tween


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = true
	InputSetup.ensure_actions()
	if clock == null:
		clock = get_node_or_null("/root/DayNightManager")
	if has_node("Ui"):
		_bind_scene_ui()
	elif _panel == null:
		_build_ui()
	_set_main_card_visible(false)
	_wire_sub_panels()
	_refresh_discoverability()


func _unhandled_input(event: InputEvent) -> void:
	if _exiting_to_menu:
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(InputSetup.PAUSE_TOGGLE):
		toggle()
		get_viewport().set_input_as_handled()
		return
	# Mission 10 Phase 5: Esc menutup sub-panel / UI paling atas; bila tidak ada, buka Jeda.
	if event.is_action_pressed(&"ui_cancel"):
		if is_open():
			if _close_open_sub_panel():
				get_viewport().set_input_as_handled()
				return
			close()
			get_viewport().set_input_as_handled()
			return
		if UiBackStack.close_top(self):
			get_viewport().set_input_as_handled()
			return
		if open():
			get_viewport().set_input_as_handled()


# --- UI (Mission 9: menu jeda yang benar-benar terlihat) --------------------

func _bind_scene_ui() -> void:
	var ui := get_node("Ui")
	_dim = ui.get_node_or_null("Dim") as Control
	if _dim is ColorRect:
		_dim_base_color = (_dim as ColorRect).color
	_center = ui.get_node_or_null("Center") as Control
	_panel = ui.get_node_or_null("Center/Card") as Control
	_esc_hint = ui.get_node_or_null("%EscHint") as Label

	var resume_btn := ui.get_node_or_null("%ResumeButton") as Button
	var settings_btn := ui.get_node_or_null("%SettingsButton") as Button
	var help_btn := ui.get_node_or_null("%HelpButton") as Button
	var menu_btn := ui.get_node_or_null("%MenuButton") as Button

	_resume_button = resume_btn
	_menu_button = menu_btn

	if resume_btn != null:
		resume_btn.pressed.connect(_on_resume_pressed)
	if settings_btn != null:
		settings_btn.pressed.connect(_open_settings)
	if help_btn != null:
		help_btn.pressed.connect(_open_help)
	if menu_btn != null:
		menu_btn.pressed.connect(_on_exit_to_main_menu_pressed)

	_register_menu_buttons([resume_btn, settings_btn, help_btn, menu_btn])


func _register_menu_buttons(buttons: Array) -> void:
	_menu_buttons.clear()
	for raw_btn in buttons:
		var btn := raw_btn as Button
		if btn == null:
			continue
		_menu_buttons.append(btn)
		_recenter_control_pivot(btn)
		btn.resized.connect(_recenter_control_pivot.bind(btn))
		btn.mouse_entered.connect(_on_menu_button_hovered.bind(btn))
		btn.gui_input.connect(_on_menu_button_gui_input.bind(btn))
		btn.focus_entered.connect(_on_menu_button_focus_changed.bind(btn, true))
		btn.focus_exited.connect(_on_menu_button_focus_changed.bind(btn, false))


func _on_menu_button_hovered(btn: Button) -> void:
	if btn == null or _is_ui_locked():
		return
	btn.remove_theme_stylebox_override("hover")
	if not btn.has_focus():
		btn.grab_focus()


func _on_menu_button_gui_input(event: InputEvent, btn: Button) -> void:
	if _is_ui_locked():
		return
	if event is InputEventMouseMotion and btn != null:
		btn.remove_theme_stylebox_override("hover")
		if not btn.has_focus():
			btn.grab_focus()


func _on_menu_button_focus_changed(btn: Button, active: bool) -> void:
	if _is_ui_locked():
		return
	if active:
		for other in _menu_buttons:
			if other != null and other != btn:
				other.add_theme_stylebox_override("hover", other.get_theme_stylebox("normal"))
		btn.remove_theme_stylebox_override("hover")
	_tween_menu_button(btn, active)


func _tween_menu_button(btn: Button, active: bool) -> void:
	if btn == null or not is_instance_valid(btn):
		return
	_recenter_control_pivot(btn)
	_kill_tween(_button_tweens.get(btn) as Tween)
	var target_scale := Vector2(1.05, 1.05) if active else Vector2.ONE
	var target_tint := Color(1.1, 1.06, 1.0, 1.0) if active else Color.WHITE
	var tween := create_tween().set_parallel(true)
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	(
		tween
		.tween_property(btn, "scale", target_scale, 0.14)
		.set_trans(Tween.TRANS_QUAD)
		.set_ease(Tween.EASE_OUT)
	)
	(
		tween
		.tween_property(btn, "modulate", target_tint, 0.14)
		.set_trans(Tween.TRANS_SINE)
		.set_ease(Tween.EASE_OUT)
	)
	_button_tweens[btn] = tween


## Dibangun runtime sebagai fallback bila PauseMenu di-instantiate lewat kode (.new()).
func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.color = DIM_BASE_COLOR
	dim.modulate.a = DIM_ALPHA
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	_dim = dim
	_dim_base_color = DIM_BASE_COLOR

	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.custom_minimum_size = PANEL_SIZE
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL_COLOR
	style.border_color = Color(0.85, 0.78, 0.5, 1.0)
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(16.0)
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)
	_panel = panel
	_panel.resized.connect(_on_fallback_panel_resized)

	var box := VBoxContainer.new()
	box.name = "Box"
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)

	var title := Label.new()
	title.text = TITLE_TEXT
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	box.add_child(title)

	_resume_button = _add_button(box, "Lanjutkan", Callable(self, &"_on_resume_pressed"))
	var settings_btn := _add_button(box, "Pengaturan", Callable(self, &"_open_settings"))
	var help_btn := _add_button(box, "Bantuan", Callable(self, &"_open_help"))
	_menu_button = _add_button(box, "Menu Utama", Callable(self, &"_on_exit_to_main_menu_pressed"))
	_register_menu_buttons([_resume_button, settings_btn, help_btn, _menu_button])

	var hint := Label.new()
	hint.text = HINT_TEXT
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 10)
	hint.add_theme_color_override("font_color", Color(0.75, 0.78, 0.72, 1.0))
	box.add_child(hint)

	_esc_hint = Label.new()
	_esc_hint.name = "EscHint"
	_esc_hint.text = ESC_HINT_TEXT
	_esc_hint.add_theme_font_size_override("font_size", 10)
	_esc_hint.add_theme_color_override("font_color", Color(0.78, 0.82, 0.76, 0.7))
	_esc_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_esc_hint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_esc_hint.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_esc_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_esc_hint.offset_left = -120.0
	_esc_hint.offset_top = -28.0
	_esc_hint.offset_right = -8.0
	_esc_hint.offset_bottom = -8.0
	add_child(_esc_hint)


func _on_fallback_panel_resized() -> void:
	if _panel != null and _center == null and not _closing and not _exiting_to_menu:
		_panel_rest_y = _panel.position.y
		_has_panel_rest_y = true


func _process(_delta: float) -> void:
	_refresh_discoverability()


## Label "Esc: Jeda": tersembunyi saat Jeda/animasi keluar/panel modal tampil
## atau saat pengaturan "Sembunyikan HUD" aktif.
func _refresh_discoverability() -> void:
	if _esc_hint == null:
		return
	var show_hint := not is_open() and not _closing and not _exiting_to_menu
	if show_hint:
		if _settings_service == null or not is_instance_valid(_settings_service):
			_settings_service = SettingsService.find_service(self)
		if _settings_service != null and _settings_service.is_hud_hidden():
			show_hint = false
	if show_hint:
		for node in blockers:
			if _is_blocking(node):
				show_hint = false
				break
	_esc_hint.visible = show_hint


func get_esc_hint_label() -> Label:
	return _esc_hint


func get_title_text() -> String:
	return TITLE_TEXT


func _add_button(parent: Node, text: String, handler: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_ALL
	button.add_theme_font_size_override("font_size", 14)
	button.pressed.connect(handler)
	parent.add_child(button)
	return button


func get_panel() -> Control:
	return _panel


func _wire_sub_panels() -> void:
	if _settings_panel == null or not is_instance_valid(_settings_panel):
		_settings_panel = get_node_or_null("SettingsPanel")
	if _settings_panel != null and _settings_panel.has_signal(&"closed"):
		var on_closed := Callable(self, &"_on_sub_panel_closed")
		if not _settings_panel.is_connected(&"closed", on_closed):
			_settings_panel.connect(&"closed", on_closed)
	if _help_panel == null or not is_instance_valid(_help_panel):
		_help_panel = get_node_or_null("HelpPanel")
	if _help_panel != null and _help_panel.has_signal(&"toggled_open"):
		var on_help := Callable(self, &"_on_help_toggled")
		if not _help_panel.is_connected(&"toggled_open", on_help):
			_help_panel.connect(&"toggled_open", on_help)


func _set_main_card_visible(is_shown: bool) -> void:
	if _panel != null:
		_panel.visible = is_shown
	if _dim != null:
		_dim.visible = is_shown


func _on_sub_panel_closed() -> void:
	if is_open() and not _exiting_to_menu:
		_set_main_card_visible(true)
		_focus_resume()


func _on_help_toggled(help_open: bool) -> void:
	if help_open:
		_set_main_card_visible(false)
	elif is_open() and not _exiting_to_menu:
		_set_main_card_visible(true)
		_focus_resume()


func _focus_resume() -> void:
	if _is_ui_locked():
		return
	for btn in _menu_buttons:
		if btn != null and is_instance_valid(btn) and btn.is_visible_in_tree():
			if Rect2(Vector2.ZERO, btn.size).has_point(btn.get_local_mouse_position()):
				btn.remove_theme_stylebox_override("hover")
				btn.grab_focus()
				return
	if _resume_button != null and is_instance_valid(_resume_button) and _resume_button.is_visible_in_tree():
		_resume_button.grab_focus()


func _on_resume_pressed() -> void:
	if _exiting_to_menu:
		return
	close(_resume_button)


func _open_settings() -> void:
	if _is_ui_locked():
		return
	_wire_sub_panels()
	settings_requested.emit()
	if _settings_panel != null and _settings_panel.has_method(&"open"):
		_set_main_card_visible(false)
		_settings_panel.open()


func _open_help() -> void:
	if _is_ui_locked():
		return
	_wire_sub_panels()
	help_requested.emit()
	if _help_panel != null and _help_panel.has_method(&"open"):
		_set_main_card_visible(false)
		_help_panel.open()


func _close_open_sub_panel() -> bool:
	for node in [_settings_panel, _help_panel]:
		if node != null and is_instance_valid(node) and node.has_method(&"is_open") and bool(node.call(&"is_open")):
			if node.has_method(&"close"):
				node.call(&"close")
			if is_open():
				_set_main_card_visible(true)
			return true
	return false


func _close_sub_panels() -> void:
	for node in [_settings_panel, _help_panel]:
		if node != null and is_instance_valid(node) and node.has_method(&"close"):
			node.close()


func can_open() -> bool:
	if _exiting_to_menu:
		return false
	if _paused_by_menu:
		return true
	for node in blockers:
		if _is_blocking(node):
			return false
	return true


## Node boleh menentukan sendiri apakah ia memblokir jeda (`blocks_pause()`);
## HUD petunjuk yang selalu terlihat tidak boleh mengunci menu Jeda.
func _is_blocking(node: Node) -> bool:
	if node == null or not is_instance_valid(node):
		return false
	if node.has_method(&"blocks_pause"):
		return bool(node.call(&"blocks_pause"))
	if node.has_method(&"is_showing") and node.is_showing():
		return true
	if node.has_method(&"is_open") and node.is_open():
		return true
	return false


## Mission 9: beku lewat FreezeController bila scene memasangnya; kalau tidak,
## jalur lama (paused + skala 0) tetap dipakai.
func _freezer() -> FreezeController:
	return FreezeController.find_controller(self)


func open() -> bool:
	if _paused_by_menu or not can_open():
		return false
	_paused_by_menu = true
	_closing = false
	var freezer := _freezer()
	if freezer != null:
		freezer.request(FreezeController.REASON_PAUSE)
		_previous_scale = freezer.get_previous_time_scale()
	else:
		_previous_scale = 1.0
		if clock != null and clock.has_method(&"get_time_scale"):
			_previous_scale = clock.get_time_scale()
		get_tree().paused = true
		if clock != null and clock.has_method(&"set_time_scale"):
			clock.set_time_scale(0.0)
	visible = true
	_reset_visual_state()
	_play_open_anim()
	_refresh_discoverability()
	_focus_resume()
	paused.emit()
	return true


func close(trigger_button: Button = null) -> void:
	if not _paused_by_menu:
		if not _exiting_to_menu:
			_set_main_card_visible(false)
		return
	_paused_by_menu = false
	var freezer := _freezer()
	if freezer != null:
		freezer.release(FreezeController.REASON_PAUSE)
	else:
		get_tree().paused = false
		if clock != null and clock.has_method(&"set_time_scale"):
			clock.set_time_scale(_previous_scale)
	_close_sub_panels()

	if _exiting_to_menu:
		if _panel != null:
			_panel.visible = false
		resumed.emit()
		return

	_closing = true
	_lock_buttons_for_exit()
	if _dim != null:
		# Bebaskan klik mouse ke gameplay segera saat animasi tutup berjalan.
		_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE

	if _panel != null and DisplayServer.get_name() != "headless":
		_play_exit_animation(ExitStyle.RESUME, trigger_button, _on_resume_exit_done)
	else:
		_on_resume_exit_done()
	resumed.emit()


func toggle() -> void:
	if _exiting_to_menu:
		return
	if is_open():
		close()
	else:
		open()


func is_open() -> bool:
	return _paused_by_menu


func get_previous_time_scale() -> float:
	return _previous_scale


func request_settings() -> void:
	settings_requested.emit()


func request_help() -> void:
	help_requested.emit()


func request_main_menu() -> void:
	var came_from_exit_anim := _exiting_to_menu
	_exiting_to_menu = true
	close()
	if not came_from_exit_anim:
		_exiting_to_menu = false
		_set_main_card_visible(false)
	main_menu_requested.emit()


# --- Animasi Masuk & Keluar -------------------------------------------------

func _play_open_anim() -> void:
	_kill_tween(_panel_tween)
	_kill_tween(_dim_tween)

	var slide_target := _get_slide_target()
	var rest_y := _get_slide_rest_y(slide_target)

	if _panel != null:
		_recenter_control_pivot(_panel)
		_panel.scale = EXIT_CARD_SCALE
		_panel.modulate.a = 0.0
	if slide_target != null:
		slide_target.position.y = rest_y + OPEN_OFFSET_Y
	if _dim != null:
		_dim.modulate.a = 0.0

	_panel_tween = create_tween().set_parallel(true)
	_panel_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	if _dim != null:
		_panel_tween.tween_property(_dim, "modulate:a", DIM_ALPHA, 0.18).set_trans(Tween.TRANS_SINE)
	if _panel != null:
		_panel_tween.tween_property(_panel, "modulate:a", 1.0, 0.18).set_trans(Tween.TRANS_SINE)
		(
			_panel_tween
			.tween_property(_panel, "scale", Vector2.ONE, OPEN_UI_TIME)
			.set_trans(Tween.TRANS_BACK)
			.set_ease(Tween.EASE_OUT)
		)
	if slide_target != null:
		(
			_panel_tween
			.tween_property(slide_target, "position:y", rest_y, OPEN_UI_TIME)
			.set_trans(Tween.TRANS_CUBIC)
			.set_ease(Tween.EASE_OUT)
		)


func _on_exit_to_main_menu_pressed() -> void:
	if _exiting_to_menu:
		return
	_exiting_to_menu = true
	_closing = false
	_close_sub_panels()
	_lock_buttons_for_exit()
	if _dim != null:
		_dim.visible = true
		_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_refresh_discoverability()

	if DisplayServer.get_name() == "headless":
		request_main_menu()
		return

	_play_exit_animation(ExitStyle.MAIN_MENU, _menu_button, request_main_menu)


## Koreografi keluar yang selaras dengan MainMenuAnimator:
## - Tactile press singkat pada tombol pemicu.
## - Card meluncur turun, mengecil (0.95x), dan memudar dengan kurva Cubic Ease-In.
## - Dim memudar ke 0.0 (RESUME) atau menutup penuh ke warna espresso (MAIN_MENU).
func _play_exit_animation(style: ExitStyle, trigger_button: Button, on_done: Callable) -> void:
	_kill_tween(_panel_tween)
	_kill_tween(_dim_tween)

	var is_main_menu := style == ExitStyle.MAIN_MENU
	var ui_time := EXIT_UI_TIME if is_main_menu else RESUME_UI_TIME
	var offset_y := EXIT_OFFSET_Y if is_main_menu else RESUME_OFFSET_Y
	var card_delay := EXIT_CARD_DELAY if is_main_menu else 0.0

	var slide_target := _get_slide_target()
	var rest_y := _get_slide_rest_y(slide_target)

	_panel_tween = create_tween().set_parallel(true)
	_panel_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)

	if trigger_button != null and is_instance_valid(trigger_button):
		_recenter_control_pivot(trigger_button)
		(
			_panel_tween
			.tween_property(trigger_button, "scale", PRESS_SCALE, PRESS_TIME)
			.set_trans(Tween.TRANS_QUAD)
			.set_ease(Tween.EASE_OUT)
		)

	if _panel != null:
		_recenter_control_pivot(_panel)
		(
			_panel_tween
			.tween_property(_panel, "modulate:a", 0.0, ui_time * 0.9)
			.set_delay(card_delay)
			.set_trans(Tween.TRANS_SINE)
			.set_ease(Tween.EASE_IN)
		)
		(
			_panel_tween
			.tween_property(_panel, "scale", EXIT_CARD_SCALE, ui_time)
			.set_delay(card_delay)
			.set_trans(Tween.TRANS_CUBIC)
			.set_ease(Tween.EASE_IN)
		)

	if slide_target != null:
		(
			_panel_tween
			.tween_property(slide_target, "position:y", rest_y + offset_y, ui_time)
			.set_delay(card_delay)
			.set_trans(Tween.TRANS_CUBIC)
			.set_ease(Tween.EASE_IN)
		)

	if _dim != null:
		_dim_tween = create_tween()
		_dim_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		if is_main_menu:
			if _dim is ColorRect:
				(_dim as ColorRect).color = ENTER_BG_COLOR
			_dim_tween.tween_interval(EXIT_FADE_DELAY)
			_dim_tween.tween_property(_dim, "modulate:a", 1.0, EXIT_FADE_TIME).set_trans(Tween.TRANS_SINE)
			if on_done.is_valid():
				_dim_tween.tween_callback(on_done)
		else:
			_dim_tween.tween_property(_dim, "modulate:a", 0.0, ui_time).set_trans(Tween.TRANS_SINE)
			if on_done.is_valid():
				_dim_tween.tween_callback(on_done)
	elif on_done.is_valid():
		_panel_tween.chain().tween_callback(on_done)


func _on_resume_exit_done() -> void:
	_closing = false
	_reset_visual_state()
	if not _paused_by_menu and not _exiting_to_menu:
		_set_main_card_visible(false)
	_refresh_discoverability()


func _reset_visual_state() -> void:
	_kill_all_button_tweens()
	for btn in _menu_buttons:
		if btn != null and is_instance_valid(btn):
			btn.scale = Vector2.ONE
			btn.modulate = Color.WHITE
			btn.remove_theme_stylebox_override("hover")
	if _panel != null:
		_panel.visible = true
		_panel.scale = Vector2.ONE
		_panel.modulate.a = 1.0
	var slide_target := _get_slide_target()
	if slide_target != null:
		slide_target.position.y = _get_slide_rest_y(slide_target)
	if _dim != null:
		_dim.visible = true
		_dim.mouse_filter = Control.MOUSE_FILTER_STOP
		if _dim is ColorRect:
			(_dim as ColorRect).color = _dim_base_color
		_dim.modulate.a = DIM_ALPHA


func _lock_buttons_for_exit() -> void:
	_kill_all_button_tweens()
	var viewport := get_viewport()
	if viewport != null:
		var focused := viewport.gui_get_focus_owner()
		if focused != null:
			focused.release_focus()


func _is_ui_locked() -> bool:
	return _exiting_to_menu or _closing or not _paused_by_menu


func _get_slide_target() -> Control:
	if _center != null:
		return _center
	return _panel


func _get_slide_rest_y(target: Control) -> float:
	if target == null:
		return 0.0
	if target == _center:
		return 0.0
	if not _has_panel_rest_y:
		_panel_rest_y = target.position.y
		_has_panel_rest_y = true
	return _panel_rest_y


func _recenter_control_pivot(ctrl: Control) -> void:
	ctrl.pivot_offset = ctrl.size * 0.5


func _exit_tree() -> void:
	_kill_tween(_panel_tween)
	_kill_tween(_dim_tween)
	_kill_all_button_tweens()


func _kill_all_button_tweens() -> void:
	for key in _button_tweens:
		_kill_tween(_button_tweens[key] as Tween)
	_button_tweens.clear()


func _kill_tween(tween: Tween) -> void:
	if tween != null and tween.is_valid():
		tween.kill()
