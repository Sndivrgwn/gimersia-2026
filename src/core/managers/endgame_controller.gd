class_name EndgameController
extends Node

## Endgame Hari 7 (spesifikasi V8 §7.8): banner pagi Hari 7, status rescue,
## arah/​jarak ke Beacon, dan Victory dari SignalBeacon.
##
## Anti-softlock boar sudah ditangani `FaunaQuota` pada `rescue_started`; modul
## ini tidak menspawn apa pun.

signal banner_shown(text: String)
signal rescue_ready
signal rescue_failed
signal victory

const BANNER_TEXT := (
	"Kapal penyelamat terlihat di cakrawala! Siapkan Suar Darurat dan "
	+ "bertahanlah melewati malam terakhir..."
)
const RESCUE_TEXT := "Fajar! Beacon aktif - nyalakan Suar Darurat di Signal Beacon dalam 3 menit!"
const RESCUE_TIME_LIMIT := 180.0
const PLAYER_GROUP := &"player"

@export var clock: Node
@export var player: Node
@export var beacon: SignalBeacon
@export var rescue_time_limit: float = RESCUE_TIME_LIMIT

var _bound: bool = false
var _rescue_timer_active: bool = false
var _rescue_time_remaining: float = 0.0
var _rescue_failed_emitted: bool = false
var _victory_emitted: bool = false


func _ready() -> void:
	add_to_group(&"endgame_controller")
	_bind()


func _process(delta: float) -> void:
	if _rescue_timer_active:
		advance_rescue_timer(delta)


func setup(p_clock: Node, p_player: Node, p_beacon: SignalBeacon) -> void:
	clock = p_clock
	player = p_player
	beacon = p_beacon
	_bound = false
	_bind()


## Majukan timer batas waktu menyalakan suar saat fase rescue (juga dipakai unit test).
func advance_rescue_timer(delta: float) -> void:
	if not _rescue_timer_active or delta <= 0.0:
		return
	_rescue_time_remaining = maxf(_rescue_time_remaining - delta, 0.0)
	if _rescue_time_remaining <= 0.0:
		_rescue_timer_active = false
		_rescue_failed_emitted = true
		rescue_failed.emit()


func get_rescue_time_remaining() -> float:
	return _rescue_time_remaining


func is_rescue_timer_active() -> bool:
	return _rescue_timer_active


# --- Read API ---------------------------------------------------------------

func is_rescue_active() -> bool:
	if clock == null:
		return false
	if "rescue_triggered" in clock:
		return bool(clock.rescue_triggered)
	return false


func get_beacon() -> SignalBeacon:
	_bind()
	return beacon


func get_beacon_position() -> Vector2:
	var target := get_beacon()
	if target == null:
		return Vector2.ZERO
	return target.global_position


func get_beacon_direction() -> Vector2:
	var target := get_beacon()
	if target == null or player == null or not (player is Node2D):
		return Vector2.ZERO
	var offset := target.global_position - (player as Node2D).global_position
	if offset.length_squared() <= 0.0001:
		return Vector2.ZERO
	return offset.normalized()


func get_beacon_distance() -> float:
	var target := get_beacon()
	if target == null or player == null or not (player is Node2D):
		return 0.0
	return (player as Node2D).global_position.distance_to(target.global_position)


func can_use_beacon() -> bool:
	var target := get_beacon()
	return target != null and target.can_interact(null)


# --- Internal ---------------------------------------------------------------

func _bind() -> void:
	if _bound:
		return
	if clock == null:
		clock = get_node_or_null("/root/DayNightManager")
	if player == null:
		var tree := get_tree()
		if tree != null:
			player = tree.get_first_node_in_group(PLAYER_GROUP)
	if beacon == null:
		var tree := get_tree()
		if tree != null:
			beacon = tree.get_first_node_in_group(&"signal_beacon") as SignalBeacon

	if clock != null:
		if clock.has_signal(&"day_started") and not clock.day_started.is_connected(_on_day_started):
			clock.day_started.connect(_on_day_started)
		if clock.has_signal(&"rescue_started") and not clock.rescue_started.is_connected(_on_rescue_started):
			clock.rescue_started.connect(_on_rescue_started)
	if beacon != null and not beacon.victory_triggered.is_connected(_on_beacon_victory):
		beacon.victory_triggered.connect(_on_beacon_victory)

	if is_rescue_active() and not _rescue_timer_active and not _victory_emitted and not _rescue_failed_emitted:
		_start_rescue_timer()

	_bound = true


func _start_rescue_timer() -> void:
	_rescue_time_remaining = maxf(rescue_time_limit, 0.0)
	_rescue_timer_active = true


func _on_day_started(day: int) -> void:
	if clock == null:
		return
	var max_days := 1
	if clock.has_method(&"get_max_days"):
		max_days = int(clock.get_max_days())
	if day == max_days:
		banner_shown.emit(BANNER_TEXT)


func _on_rescue_started() -> void:
	if not _victory_emitted and not _rescue_failed_emitted:
		_start_rescue_timer()
	rescue_ready.emit()
	banner_shown.emit(RESCUE_TEXT)


func _on_beacon_victory() -> void:
	_rescue_timer_active = false
	_victory_emitted = true
	victory.emit()
