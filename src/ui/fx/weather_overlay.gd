class_name WeatherOverlay
extends CanvasLayer

## Overlay visual cuaca (garis hujan ala prolog, petir badai, & tint gelap/kabut) di bawah HUD.
## Transisi tint dan intensitas hujan dilakukan via Tween agar smooth.

const WeatherManagerScript := preload("res://src/core/managers/weather_manager.gd")

## Durasi fade tint (detik).
const TINT_FADE_DURATION := 2.5
## Durasi fade in/out garis hujan (detik).
const RAIN_FADE_DURATION := 1.5

var _tint: ColorRect
var _rain_layer: Control
var _weather_manager: Node
var _tint_tween: Tween
var _rain_tween: Tween

var _elapsed: float = 0.0
var _rain_alpha: float = 0.0
var _rain_intensity: float = 0.0
var _is_storm: bool = false


func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_build_visuals()
	_bind_weather()


func _process(delta: float) -> void:
	if _rain_alpha <= 0.001:
		return
	_elapsed += delta
	if _rain_layer != null:
		_rain_layer.queue_redraw()


func _build_visuals() -> void:
	_tint = ColorRect.new()
	_tint.name = "WeatherTint"
	_tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tint.color = Color(0.55, 0.62, 0.72, 0.0)
	add_child(_tint)

	_rain_layer = Control.new()
	_rain_layer.name = "RainLayer"
	_rain_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rain_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rain_layer.draw.connect(_on_rain_draw)
	add_child(_rain_layer)


func _bind_weather() -> void:
	var tree := get_tree()
	if tree == null:
		return
	_weather_manager = tree.get_first_node_in_group(WeatherManagerScript.GROUP)
	if _weather_manager == null:
		return
	if not _weather_manager.weather_changed.is_connected(_on_weather_changed):
		_weather_manager.weather_changed.connect(_on_weather_changed)
	_apply_weather(int(_weather_manager.call(&"get_weather")))


func _on_weather_changed(weather: int, _name: String, _desc: String) -> void:
	_apply_weather(weather)


func _apply_weather(weather: int) -> void:
	if _weather_manager == null:
		return
	var rain_intensity := float(_weather_manager.call(&"get_rain_intensity"))
	var fog_alpha := float(_weather_manager.call(&"get_fog_alpha"))
	_is_storm = weather == WeatherManagerScript.Weather.STORM

	# --- Tint (hujan mendung/gelap, badai pekat, atau kabut) ---
	if _tint != null:
		var target_color := Color(0.60, 0.66, 0.74, fog_alpha)
		if weather == WeatherManagerScript.Weather.RAIN:
			target_color = Color(0.08, 0.12, 0.22, 0.34)
		elif _is_storm:
			target_color = Color(0.05, 0.08, 0.15, 0.50)
		if _tint_tween != null and _tint_tween.is_valid():
			_tint_tween.kill()
		_tint_tween = create_tween()
		_tint_tween.set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
		_tint_tween.tween_property(_tint, "color", target_color, TINT_FADE_DURATION)

	# --- Garis hujan ala prolog (fade in/out via _rain_alpha) ---
	if rain_intensity > 0.0:
		_rain_intensity = rain_intensity
	if _rain_tween != null and _rain_tween.is_valid():
		_rain_tween.kill()
	_rain_tween = create_tween()
	_rain_tween.set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	var target_alpha := 1.0 if rain_intensity > 0.0 else 0.0
	_rain_tween.tween_property(self, "_rain_alpha", target_alpha, RAIN_FADE_DURATION)
	if target_alpha <= 0.0:
		_rain_tween.tween_callback(func() -> void:
			_rain_intensity = 0.0
			if _rain_layer != null:
				_rain_layer.queue_redraw()
		)


func _on_rain_draw() -> void:
	if _rain_layer == null or _rain_alpha <= 0.001:
		return
	var s := _rain_layer.size
	if s.x <= 1.0 or s.y <= 1.0:
		return
	var count := 90 if _rain_intensity >= 0.9 else 54
	var base_alpha := 0.36 if _is_storm else 0.28
	var col := Color(0.78, 0.88, 1.0, base_alpha * _rain_alpha)
	for i in range(count):
		var seed_x := fmod(float(i) * 97.31, 1.0)
		var seed_y := fmod(float(i) * 53.17, 1.0)
		var x := fposmod(seed_x * s.x - _elapsed * 520.0, s.x)
		var y := fposmod(seed_y * s.y + _elapsed * 760.0, s.y)
		_rain_layer.draw_line(Vector2(x, y), Vector2(x - 14.0, y + 26.0), col, 1.6)

	if _is_storm:
		var flash := _lightning_pulse(_elapsed)
		if flash > 0.05:
			_rain_layer.draw_rect(Rect2(Vector2.ZERO, s), Color(0.88, 0.94, 1.0, flash * 0.14 * _rain_alpha))


func _lightning_pulse(t: float) -> float:
	var cycle := fmod(t, 4.2)
	if cycle < 0.08:
		return 1.0 - (cycle / 0.08)
	if cycle > 0.14 and cycle < 0.24:
		return 0.7 * (1.0 - (cycle - 0.14) / 0.10)
	return 0.0
