extends CanvasLayer

## Fase 1A: satu baris tujuan harian di HUD (kanan atas).
##
## Read-only. Tujuan dibaca dari `daily_goals.tres` dan dievaluasi dari state
## hidup (tas pemain, struktur camp, base), jadi tidak ada progres yang perlu
## disimpan. Semua tujuan hari itu tampil dalam satu baris; tujuan yang sudah
## selesai dicoret dan ikut dihitung pada `(n/m)`.

const CONFIG_PATH := "res://src/data/configs/daily_goals.tres"
const PLAYER_GROUP := &"player"
const REFRESH_INTERVAL := 0.4
const FALLBACK_TEXT := "jelajahi pulau dan siapkan bertahan malam"
## Warna tujuan yang sudah selesai (dicoret) dan penghitung (n/m).
const DONE_HEX := "a08e7e"
const COUNT_HEX := "6e5645"
const GOAL_SEPARATOR := ", "

@export var config: DailyGoalConfig
@export var clock: Node

var _label: RichTextLabel
var _player: Node
var _camp: Node
var _anchor: Node
var _timer: float = 0.0
var _last_text: String = ""


func _ready() -> void:
	layer = 12
	process_mode = Node.PROCESS_MODE_ALWAYS
	if config == null:
		config = load(CONFIG_PATH) as DailyGoalConfig
	_label = get_node_or_null("Root/GoalPanel/Margin/VBox/GoalLabel") as RichTextLabel
	refresh()


func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = REFRESH_INTERVAL
	refresh()


# --- API --------------------------------------------------------------------

## Teks baris tujuan saat ini tanpa markup (dipakai tes dan debug).
func get_text() -> String:
	return _last_text


func refresh() -> void:
	var day := _current_day()
	var goals: Array[DailyGoal] = []
	if config != null:
		goals = config.get_goals_for_day(day)
	var plain := ""
	var rich := ""
	if goals.is_empty():
		plain = "Hari %d: %s" % [day, FALLBACK_TEXT]
		rich = plain
	else:
		_bind()
		var inventory := _inventory()
		var met := 0
		var plain_parts: Array[String] = []
		var rich_parts: Array[String] = []
		for goal in goals:
			var done := goal.is_met(inventory, _camp, _anchor)
			if done:
				met += 1
			plain_parts.append(goal.describe())
			if done:
				rich_parts.append("[s][color=#%s]%s[/color][/s]" % [DONE_HEX, goal.describe()])
			else:
				rich_parts.append(goal.describe())
		plain = "Hari %d: %s  (%d/%d)" % [day, GOAL_SEPARATOR.join(plain_parts), met, goals.size()]
		rich = "Hari %d: %s  [color=#%s](%d/%d)[/color]" % [
			day, GOAL_SEPARATOR.join(rich_parts), COUNT_HEX, met, goals.size()
		]
	if plain == _last_text:
		return
	_last_text = plain
	if _label != null:
		_label.text = rich


# --- Internal ---------------------------------------------------------------

func _current_day() -> int:
	if clock == null:
		clock = get_node_or_null("/root/DayNightManager")
	if clock != null and clock.has_method(&"get_current_day"):
		return int(clock.get_current_day())
	return 1


func _bind() -> void:
	var tree := get_tree()
	if tree == null:
		return
	if _player == null or not is_instance_valid(_player):
		_player = tree.get_first_node_in_group(PLAYER_GROUP)
	if _camp == null or not is_instance_valid(_camp):
		_camp = _find_node_of_type(tree.current_scene, "CampController")
	if _anchor == null or not is_instance_valid(_anchor):
		_anchor = _find_node_of_type(tree.current_scene, "CampAnchor")


func _inventory() -> Node:
	if _player == null or not is_instance_valid(_player):
		return null
	return _player.get_node_or_null("InventoryComponent")


func _find_node_of_type(root: Node, type_name: String) -> Node:
	if root == null:
		return null
	if root.is_class(type_name):
		return root
	var matches := root.find_children("", type_name, true, false)
	return matches[0] if not matches.is_empty() else null
