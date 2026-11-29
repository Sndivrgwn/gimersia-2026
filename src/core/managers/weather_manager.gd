class_name WeatherManager
extends Node

## Pengelola cuaca / event harian acak (Cerah, Hujan, Kabut, Badai).
## Terhubung ke DayNightManager untuk mengganti cuaca tiap pergantian hari/malam,
## plus rolling berkala setiap beberapa menit agar cuaca lebih dinamis.
## Menyediakan pengali drain untuk Campfire & NeedsComponent.

signal weather_changed(weather: int, weather_name: String, description: String)

enum Weather { CLEAR, RAIN, FOG, STORM }

const GROUP := &"weather_manager"

const WEATHER_INFO := {
	Weather.CLEAR: {
		"name": "Cerah",
		"description": "Cuaca tenang.",
		"campfire_drain": 1.0,
		"fatigue_drain": 1.0,
		"hunger_drain": 1.0,
		"rain_intensity": 0.0,
		"fog_alpha": 0.0,
	},
	Weather.RAIN: {
		"name": "Hujan",
		"description": "Api unggun lebih cepat padam & stamina lebih boros.",
		"campfire_drain": 1.5,
		"fatigue_drain": 1.25,
		"hunger_drain": 1.0,
		"rain_intensity": 0.6,
		"fog_alpha": 0.12,
	},
	Weather.FOG: {
		"name": "Kabut",
		"description": "Jarak pandang menyempit & rasa lapar meningkat.",
		"campfire_drain": 1.1,
		"fatigue_drain": 1.0,
		"hunger_drain": 1.15,
		"rain_intensity": 0.0,
		"fog_alpha": 0.35,
	},
	Weather.STORM: {
		"name": "Badai",
		"description": "Api sangat cepat padam, stamina & lapar jauh lebih boros!",
		"campfire_drain": 2.0,
		"fatigue_drain": 1.4,
		"hunger_drain": 1.25,
		"rain_intensity": 1.0,
		"fog_alpha": 0.25,
	},
}

@export var clock: Node
## Peluang berbobot: [CLEAR, RAIN, FOG, STORM]. CLEAR paling besar agar paling sering cerah.
@export var weights: Array[float] = [0.55, 0.20, 0.15, 0.10]
## Aktifkan rolling berkala (selain di pergantian hari/malam).
@export var periodic_roll_enabled: bool = true
## Interval minimum rolling berkala (detik real-time, default 3 menit).
@export var periodic_roll_interval_min: float = 180.0
## Interval maksimum rolling berkala (detik real-time, default 3 menit).
@export var periodic_roll_interval_max: float = 180.0
## Maksimal berapa kali berturut-turut cuaca boleh Cerah sebelum pity memaksa ganti cuaca.
@export var pity_clear_limit: int = 2

var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _current_weather: int = Weather.CLEAR
var _clear_streak: int = 0
var _periodic_timer: float = 0.0
var _next_roll_interval: float = 0.0
var _periodic_active: bool = false


func _enter_tree() -> void:
	add_to_group(GROUP)


func _ready() -> void:
	rng.randomize()
	if clock == null:
		clock = get_node_or_null("/root/DayNightManager")
	_connect_clock()
	set_weather(Weather.CLEAR)
	_reset_periodic_timer()
	_periodic_active = true


func _process(delta: float) -> void:
	if not periodic_roll_enabled or not _periodic_active:
		return
	_periodic_timer -= delta
	if _periodic_timer <= 0.0:
		roll_weather()
		_reset_periodic_timer()


## Acak ulang interval timer periodic.
func _reset_periodic_timer() -> void:
	_next_roll_interval = rng.randf_range(periodic_roll_interval_min, periodic_roll_interval_max)
	_periodic_timer = _next_roll_interval


func _connect_clock() -> void:
	if clock == null:
		return
	if clock.has_signal(&"day_started") and not clock.day_started.is_connected(_on_day_started):
		clock.day_started.connect(_on_day_started)
	if clock.has_signal(&"night_started") and not clock.night_started.is_connected(_on_night_started):
		clock.night_started.connect(_on_night_started)
	if clock.has_signal(&"rescue_started") and not clock.rescue_started.is_connected(_on_rescue_started):
		clock.rescue_started.connect(_on_rescue_started)


func get_weather() -> int:
	return _current_weather


func get_weather_name() -> String:
	return str(WEATHER_INFO.get(_current_weather, WEATHER_INFO[Weather.CLEAR])["name"])


func get_weather_description() -> String:
	return str(WEATHER_INFO.get(_current_weather, WEATHER_INFO[Weather.CLEAR])["description"])


func get_campfire_drain_multiplier() -> float:
	return float(WEATHER_INFO.get(_current_weather, WEATHER_INFO[Weather.CLEAR])["campfire_drain"])


func get_fatigue_drain_multiplier() -> float:
	return float(WEATHER_INFO.get(_current_weather, WEATHER_INFO[Weather.CLEAR])["fatigue_drain"])


func get_hunger_drain_multiplier() -> float:
	return float(WEATHER_INFO.get(_current_weather, WEATHER_INFO[Weather.CLEAR])["hunger_drain"])


func get_rain_intensity() -> float:
	return float(WEATHER_INFO.get(_current_weather, WEATHER_INFO[Weather.CLEAR])["rain_intensity"])


func get_fog_alpha() -> float:
	return float(WEATHER_INFO.get(_current_weather, WEATHER_INFO[Weather.CLEAR])["fog_alpha"])


func set_weather(weather: int) -> void:
	if not WEATHER_INFO.has(weather):
		weather = Weather.CLEAR
	var changed := weather != _current_weather
	_current_weather = weather
	if _current_weather == Weather.CLEAR:
		_clear_streak += 1
	else:
		_clear_streak = 0
	if changed:
		weather_changed.emit(_current_weather, get_weather_name(), get_weather_description())


func roll_weather() -> int:
	# Pity: jika sudah terlalu sering Cerah berturut-turut, paksa pilih cuaca non-cerah.
	if pity_clear_limit > 0 and _clear_streak >= pity_clear_limit:
		var non_clear := _roll_from_indices([Weather.RAIN, Weather.FOG, Weather.STORM])
		if non_clear >= 0:
			set_weather(non_clear)
			return _current_weather

	var picked := _roll_from_indices([Weather.CLEAR, Weather.RAIN, Weather.FOG, Weather.STORM])
	set_weather(picked if picked >= 0 else Weather.CLEAR)
	return _current_weather


func _roll_from_indices(indices: Array[int]) -> int:
	var total := 0.0
	for idx in indices:
		if idx < weights.size():
			total += maxf(weights[idx], 0.0)
	if total <= 0.0:
		return -1
	var pick := rng.randf_range(0.0, total)
	var acc := 0.0
	for idx in indices:
		if idx >= weights.size():
			continue
		acc += maxf(weights[idx], 0.0)
		if pick <= acc:
			return idx
	return indices[0]


func _on_day_started(day: int) -> void:
	if day <= 1:
		_clear_streak = 0
		set_weather(Weather.CLEAR)
		_reset_periodic_timer()
		return
	roll_weather()


func _on_night_started(_day: int) -> void:
	roll_weather()


func _on_rescue_started() -> void:
	_periodic_active = false
	set_weather(Weather.CLEAR)
