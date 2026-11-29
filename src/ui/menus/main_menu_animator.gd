class_name MainMenuAnimator
extends Node

## Pengendali animasi ambient, interaksi tombol, dan transisi keluar MainMenuAnimated.
## Terpisah dari main_menu.gd agar seluruh logika navigasi, preload, dan overlay
## tetap rapi dan modular.

enum ExitStyle {
	ENTER_GAME,
	PROLOGUE,
	QUIT,
}

const CRAB_MIN_X := 820.0
const CRAB_MAX_X := 1100.0
const CRAB_SPEED := 42.0

const HOVER_SCALE := Vector2(1.07, 1.07)
const HOVER_TINT := Color(1.12, 1.08, 1.0, 1.0)
const IDLE_TINT := Color(1.0, 1.0, 1.0, 1.0)
const TRANSITION_TIME := 0.18

const EXIT_UI_TIME := 0.26
const EXIT_QUIT_UI_TIME := 0.22
const EXIT_BG_ZOOM_TIME := 0.36
const EXIT_BG_ZOOM_SCALE := Vector2(1.04, 1.04)

@export var background_path: NodePath = ^"../Background"
@export var animated_visuals_path: NodePath = ^"../AnimatedVisuals"
@export var title_block_path: NodePath = ^"../TitleBlock"
@export var menu_card_path: NodePath = ^"../MenuCard"
@export var version_label_path: NodePath = ^"../VersionLabel"
@export var accent_line_path: NodePath = ^"../TitleBlock/EyebrowRow/AccentLine"
@export var aurora_back_path: NodePath = ^"../AnimatedVisuals/AuroraBack"
@export var aurora_front_path: NodePath = ^"../AnimatedVisuals/AuroraFront"
@export var water_waves_path: NodePath = ^"../AnimatedVisuals/WaterWaves"
@export var plane_smoke_path: NodePath = ^"../AnimatedVisuals/PlaneSmoke"
@export var beach_crab_path: NodePath = ^"../AnimatedVisuals/BeachCrab"

var _background: Control
var _animated_visuals: Control
var _title_block: Control
var _menu_card: Control
var _version_label: Control
var _accent_line: ColorRect
var _aurora_back: TextureRect
var _aurora_front: TextureRect
var _plane_smoke: CPUParticles2D
var _beach_crab: AnimatedSprite2D

var _title_base_y := 0.0
var _aurora_back_base := Vector2.ZERO
var _aurora_front_base := Vector2.ZERO
var _crab_base_y := 0.0
var _crab_dir := 1.0
var _time := 0.0
var _exiting := false

var _waves: Array[Control] = []
var _wave_base_pos: Array[Vector2] = []

var _buttons: Array[Button] = []
var _button_tweens: Dictionary = {}
var _button_active: Dictionary = {}
var _button_phase: Dictionary = {}
var _exit_tween: Tween


func _ready() -> void:
	_background = get_node_or_null(background_path) as Control
	_animated_visuals = get_node_or_null(animated_visuals_path) as Control
	_title_block = get_node_or_null(title_block_path) as Control
	_menu_card = get_node_or_null(menu_card_path) as Control
	_version_label = get_node_or_null(version_label_path) as Control
	_accent_line = get_node_or_null(accent_line_path) as ColorRect
	_aurora_back = get_node_or_null(aurora_back_path) as TextureRect
	_aurora_front = get_node_or_null(aurora_front_path) as TextureRect
	_plane_smoke = get_node_or_null(plane_smoke_path) as CPUParticles2D
	_beach_crab = get_node_or_null(beach_crab_path) as AnimatedSprite2D

	if _title_block != null:
		_title_base_y = _title_block.position.y
	if _aurora_back != null:
		_aurora_back_base = _aurora_back.position
	if _aurora_front != null:
		_aurora_front_base = _aurora_front.position
	if _plane_smoke != null:
		_plane_smoke.emitting = true
	if _beach_crab != null:
		_crab_base_y = _beach_crab.position.y
		_beach_crab.play(&"walk")

	var waves_container := get_node_or_null(water_waves_path)
	if waves_container != null:
		for child in waves_container.get_children():
			if child is Control:
				_waves.append(child)
				_wave_base_pos.append(child.position)

	# Tunda satu frame agar ContinueButton yang dibuat dinamis di MainMenu._ready() ikut terdaftar.
	call_deferred(&"_setup_buttons")


func _process(delta: float) -> void:
	_time += delta
	_animate_ambient()
	_animate_waves()
	_animate_crab(delta)
	if not _exiting:
		_animate_idle_buttons()


## Menjalankan koreografi keluar UI sekaligus mengunci animasi idle & hover agar tidak konflik.
func play_exit_animation(style: ExitStyle, trigger_button: Button = null) -> Tween:
	_exiting = true
	_kill_all_button_tweens()
	_kill_tween(_exit_tween)

	if _plane_smoke != null:
		_plane_smoke.emitting = false

	var is_quit := style == ExitStyle.QUIT
	var ui_time := EXIT_QUIT_UI_TIME if is_quit else EXIT_UI_TIME
	var title_offset_y := 10.0 if is_quit else -20.0
	var card_offset_y := 16.0 if is_quit else 24.0
	var card_target_scale := Vector2(0.98, 0.98) if is_quit else Vector2(0.95, 0.95)

	_exit_tween = create_tween().set_parallel(true)

	# Tactile feedback singkat pada tombol yang baru ditekan.
	if trigger_button != null and is_instance_valid(trigger_button):
		_recenter_control_pivot(trigger_button)
		(
			_exit_tween
			.tween_property(trigger_button, "scale", Vector2(0.96, 0.96), 0.07)
			.set_trans(Tween.TRANS_QUAD)
			.set_ease(Tween.EASE_OUT)
		)

	if _title_block != null:
		_recenter_control_pivot(_title_block)
		(
			_exit_tween
			.tween_property(_title_block, "modulate:a", 0.0, ui_time * 0.9)
			.set_trans(Tween.TRANS_SINE)
			.set_ease(Tween.EASE_IN)
		)
		(
			_exit_tween
			.tween_property(_title_block, "position:y", _title_block.position.y + title_offset_y, ui_time)
			.set_trans(Tween.TRANS_CUBIC)
			.set_ease(Tween.EASE_IN)
		)
		if not is_quit:
			(
				_exit_tween
				.tween_property(_title_block, "scale", Vector2(0.97, 0.97), ui_time)
				.set_trans(Tween.TRANS_CUBIC)
				.set_ease(Tween.EASE_IN)
			)

	if _menu_card != null:
		_recenter_control_pivot(_menu_card)
		var card_delay := 0.0 if is_quit else 0.03
		(
			_exit_tween
			.tween_property(_menu_card, "modulate:a", 0.0, ui_time * 0.9)
			.set_delay(card_delay)
			.set_trans(Tween.TRANS_SINE)
			.set_ease(Tween.EASE_IN)
		)
		(
			_exit_tween
			.tween_property(_menu_card, "position:y", _menu_card.position.y + card_offset_y, ui_time)
			.set_delay(card_delay)
			.set_trans(Tween.TRANS_CUBIC)
			.set_ease(Tween.EASE_IN)
		)
		(
			_exit_tween
			.tween_property(_menu_card, "scale", card_target_scale, ui_time)
			.set_delay(card_delay)
			.set_trans(Tween.TRANS_CUBIC)
			.set_ease(Tween.EASE_IN)
		)

	if _version_label != null:
		(
			_exit_tween
			.tween_property(_version_label, "modulate:a", 0.0, 0.16)
			.set_trans(Tween.TRANS_SINE)
			.set_ease(Tween.EASE_IN)
		)

	if is_quit:
		if _animated_visuals != null:
			(
				_exit_tween
				.tween_property(_animated_visuals, "modulate:a", 0.45, ui_time + 0.06)
				.set_trans(Tween.TRANS_SINE)
				.set_ease(Tween.EASE_IN)
			)
	else:
		# Push-in halus ke pemandangan pulau saat masuk game atau prolog.
		if _background != null:
			_recenter_control_pivot(_background)
			(
				_exit_tween
				.tween_property(_background, "scale", EXIT_BG_ZOOM_SCALE, EXIT_BG_ZOOM_TIME)
				.set_trans(Tween.TRANS_CUBIC)
				.set_ease(Tween.EASE_IN_OUT)
			)
		if _animated_visuals != null:
			_recenter_control_pivot(_animated_visuals)
			(
				_exit_tween
				.tween_property(_animated_visuals, "scale", EXIT_BG_ZOOM_SCALE, EXIT_BG_ZOOM_TIME)
				.set_trans(Tween.TRANS_CUBIC)
				.set_ease(Tween.EASE_IN_OUT)
			)

	return _exit_tween


func _animate_ambient() -> void:
	if not _exiting:
		if _title_block != null:
			_title_block.position.y = _title_base_y + sin(_time * 1.4) * 3.0
		if _accent_line != null:
			_accent_line.modulate.a = 0.8 + sin(_time * 2.2) * 0.2

	# Aurora bergerak menyamping seperti aurora asli (layer belakang lebih redup).
	if _aurora_back != null:
		_aurora_back.position.x = _aurora_back_base.x + sin(_time * 0.45) * 44.0
		_aurora_back.position.y = _aurora_back_base.y + cos(_time * 0.35) * 5.0
		_aurora_back.modulate.a = 0.32 + sin(_time * 0.65) * 0.08
	if _aurora_front != null:
		_aurora_front.position.x = _aurora_front_base.x + sin(_time * 0.7 + 1.4) * 34.0
		_aurora_front.position.y = _aurora_front_base.y + cos(_time * 0.5) * 4.0
		_aurora_front.modulate.a = 0.66 + sin(_time * 0.85 + 0.8) * 0.14
	if _plane_smoke != null:
		_plane_smoke.gravity = Vector2(8.0 + sin(_time * 0.65) * 5.0, -6.0)


func _animate_waves() -> void:
	for i in _waves.size():
		var wave := _waves[i]
		var base := _wave_base_pos[i]
		var phase := float(i) * 1.7
		var speed := 1.1 + float(i) * 0.25
		wave.position.x = base.x + sin(_time * speed + phase) * 26.0
		wave.position.y = base.y + cos(_time * (speed * 1.3) + phase) * 3.0
		wave.modulate.a = 0.45 + sin(_time * 1.4 + phase) * 0.2


func _animate_crab(delta: float) -> void:
	if _beach_crab == null:
		return
	var next_x := _beach_crab.position.x + _crab_dir * CRAB_SPEED * delta
	if next_x >= CRAB_MAX_X:
		next_x = CRAB_MAX_X
		_crab_dir = -1.0
		_beach_crab.flip_h = true
	elif next_x <= CRAB_MIN_X:
		next_x = CRAB_MIN_X
		_crab_dir = 1.0
		_beach_crab.flip_h = false
	_beach_crab.position.x = next_x
	_beach_crab.position.y = _crab_base_y + absf(sin(_time * 5.0)) * -2.0


func _animate_idle_buttons() -> void:
	for btn in _buttons:
		if not is_instance_valid(btn):
			continue
		if bool(_button_active.get(btn, false)):
			continue
		var tween := _button_tweens.get(btn) as Tween
		if tween != null and tween.is_valid():
			continue
		var phase := float(_button_phase.get(btn, 0.0))
		var pulse := 1.0 + sin(_time * 2.1 + phase) * 0.015
		btn.scale = Vector2(pulse, pulse)


func _setup_buttons() -> void:
	if _exiting:
		return
	var root := get_parent()
	if root == null:
		return
	var candidates: Array[String] = [
		"ContinueButton",
		"StartButton",
		"ControlsButton",
		"CreditsButton",
		"SettingsButton",
		"QuitButton",
	]
	for index in candidates.size():
		var btn := root.find_child(candidates[index], true, false) as Button
		if btn == null:
			continue
		_buttons.append(btn)
		_button_phase[btn] = float(index) * 0.85
		_button_active[btn] = btn.has_focus()
		_recenter_control_pivot(btn)
		btn.resized.connect(_recenter_control_pivot.bind(btn))
		btn.mouse_entered.connect(_on_button_mouse_entered.bind(btn))
		btn.mouse_exited.connect(_on_button_state_changed.bind(btn))
		btn.focus_entered.connect(_on_button_state_changed.bind(btn))
		btn.focus_exited.connect(_on_button_state_changed.bind(btn))
		if btn.has_focus():
			_tween_button(btn, true)


func _recenter_control_pivot(ctrl: Control) -> void:
	ctrl.pivot_offset = ctrl.size * 0.5


func _on_button_mouse_entered(btn: Button) -> void:
	if _exiting:
		return
	if not btn.has_focus():
		btn.grab_focus()
	_on_button_state_changed(btn)


func _on_button_state_changed(btn: Button) -> void:
	if _exiting:
		return
	var active := btn.is_hovered() or btn.has_focus()
	if bool(_button_active.get(btn, false)) == active:
		return
	_button_active[btn] = active
	_tween_button(btn, active)


func _tween_button(btn: Button, active: bool) -> void:
	_kill_tween(_button_tweens.get(btn) as Tween)
	var target_scale := HOVER_SCALE if active else Vector2.ONE
	var target_tint := HOVER_TINT if active else IDLE_TINT
	var tween := create_tween().set_parallel(true)
	(
		tween
		.tween_property(btn, "scale", target_scale, TRANSITION_TIME)
		.set_trans(Tween.TRANS_BACK if active else Tween.TRANS_QUAD)
		.set_ease(Tween.EASE_OUT)
	)
	(
		tween
		.tween_property(btn, "modulate", target_tint, TRANSITION_TIME)
		.set_trans(Tween.TRANS_SINE)
		.set_ease(Tween.EASE_OUT)
	)
	_button_tweens[btn] = tween


func _exit_tree() -> void:
	_kill_tween(_exit_tween)
	_kill_all_button_tweens()


func _kill_all_button_tweens() -> void:
	for key in _button_tweens:
		_kill_tween(_button_tweens[key] as Tween)
	_button_tweens.clear()


func _kill_tween(tween: Tween) -> void:
	if tween != null and tween.is_valid():
		tween.kill()
