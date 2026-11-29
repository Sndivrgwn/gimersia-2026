extends GutTest

const WeatherManager := preload("res://src/core/managers/weather_manager.gd")


class StubClock extends Node:
	signal day_started(day: int)
	signal night_started(day: int)
	signal rescue_started

	func is_night() -> bool:
		return false

	func get_current_day() -> int:
		return 2

	func get_time_scale() -> float:
		return 1.0


func test_weather_defaults_clear_and_rolls_on_day_2_and_night() -> void:
	var clock := StubClock.new()
	add_child_autofree(clock)

	var manager := WeatherManager.new()
	manager.clock = clock
	manager.rng.seed = 42
	add_child_autofree(manager)

	assert_eq(manager.get_weather(), WeatherManager.Weather.CLEAR)
	assert_eq(manager.get_campfire_drain_multiplier(), 1.0)

	manager.weights = [0.0, 1.0, 0.0, 0.0]
	clock.day_started.emit(2)
	assert_eq(manager.get_weather(), WeatherManager.Weather.RAIN)
	assert_gt(manager.get_campfire_drain_multiplier(), 1.0)
	assert_gt(manager.get_fatigue_drain_multiplier(), 1.0)

	manager.weights = [0.0, 0.0, 0.0, 1.0]
	clock.night_started.emit(2)
	assert_eq(manager.get_weather(), WeatherManager.Weather.STORM)
	assert_eq(manager.get_campfire_drain_multiplier(), 2.0)

	clock.rescue_started.emit()
	assert_eq(manager.get_weather(), WeatherManager.Weather.CLEAR)


func test_storm_doubles_campfire_fuel_drain() -> void:
	var clock := StubClock.new()
	add_child_autofree(clock)

	var manager := WeatherManager.new()
	manager.clock = clock
	add_child_autofree(manager)
	manager.set_weather(WeatherManager.Weather.STORM)

	var cfg := CampfireConfig.new()
	cfg.start_lit = true
	cfg.initial_fuel_seconds = 100.0
	cfg.day_drain = 1.0

	var campfire := Campfire.new()
	campfire.config = cfg
	campfire.clock = clock
	add_child_autofree(campfire)

	campfire.tick(10.0)
	assert_almost_eq(campfire.get_fuel(), 80.0, 0.01)


func test_fog_increases_needs_hunger_drain() -> void:
	var clock := StubClock.new()
	add_child_autofree(clock)

	var manager := WeatherManager.new()
	manager.clock = clock
	add_child_autofree(manager)
	manager.set_weather(WeatherManager.Weather.FOG)

	var player := Node2D.new()
	add_child_autofree(player)

	var needs_cfg := NeedsConfig.new()
	needs_cfg.hunger_day_drain = 1.0
	needs_cfg.thirst_day_drain = 0.0

	var needs := NeedsComponent.new()
	needs.config = needs_cfg
	needs.setup(clock, null, player)
	add_child_autofree(needs)

	needs.tick(10.0)
	var expected := 100.0 - 10.0 * needs_cfg.hunger_drain_scale(clock.get_current_day()) * manager.get_hunger_drain_multiplier()
	assert_almost_eq(needs.get_value(NeedsComponent.Need.HUNGER), expected, 0.01)


func test_pity_forces_weather_change_after_clear_streak() -> void:
	var clock := StubClock.new()
	add_child_autofree(clock)

	var manager := WeatherManager.new()
	manager.clock = clock
	manager.pity_clear_limit = 2
	# Bobot CLEAR sangat dominan (99%), non-clear tetap punya bobot > 0
	manager.weights = [0.99, 0.005, 0.003, 0.002]
	manager.rng.seed = 100
	add_child_autofree(manager)

	# Awal: CLEAR (streak = 1)
	assert_eq(manager.get_weather(), WeatherManager.Weather.CLEAR)
	# Roll 1: kemungkinan besar CLEAR lagi (streak = 2) -> atau jika non-clear, tetap valid
	# Untuk memastikan deterministik: paksa CLEAR di roll pertama dengan bobot [1, 0.01, 0, 0] tapi seed bisa kita cek
	manager.set_weather(WeatherManager.Weather.CLEAR) # streak sekarang 2
	var rolled := manager.roll_weather()
	assert_ne(rolled, WeatherManager.Weather.CLEAR, "Pity harus memaksa cuaca berubah setelah 2x Cerah berturut-turut")


func test_periodic_roll_runs_every_three_minutes() -> void:
	var clock := StubClock.new()
	add_child_autofree(clock)

	var manager := WeatherManager.new()
	manager.clock = clock
	manager.weights = [0.0, 1.0, 0.0, 0.0]
	add_child_autofree(manager)

	assert_almost_eq(manager.periodic_roll_interval_min, 180.0, 0.01)
	assert_almost_eq(manager.periodic_roll_interval_max, 180.0, 0.01)

	# Simulasikan 179 detik berlalu -> belum berubah
	manager._process(179.0)
	assert_eq(manager.get_weather(), WeatherManager.Weather.CLEAR)

	# Tambah 2 detik -> lewat 180 detik, harus roll cuaca baru
	manager._process(2.0)
	assert_eq(manager.get_weather(), WeatherManager.Weather.RAIN)
