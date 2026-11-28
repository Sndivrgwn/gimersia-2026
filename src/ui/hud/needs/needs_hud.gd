extends CanvasLayer

const UiMotion := preload("res://src/ui/fx/ui_motion.gd")

## Read-only HUD untuk HP & Hunger/Thirst/Fatigue.
##
## Hanya membaca StatsComponent dan NeedsComponent (lewat sinyal dan getter)
## dan tidak menyimpan atau menulis state gameplay. CanvasLayer menjaga bar
## tetap di luar canvas dunia, sehingga tint CanvasModulate tidak menggelapkan HUD.

const PLAYER_GROUP := &"player"
const COMPONENT_NAME := "NeedsComponent"
const NORMAL_TEXT := Color(0.243137, 0.152941, 0.101961, 1.0)
const WARNING_TEXT := Color(0.65, 0.16, 0.12, 1.0)
const ROW_PATHS: Array[String] = [
	"Root/VBox/Hunger",
	"Root/VBox/Thirst",
	"Root/VBox/Fatigue",
]

## Opsional; bila kosong dicari lewat grup "player" -> NeedsComponent.
@export var needs_component: NeedsComponent

var _value_labels: Array[Label] = []
var _bars: Array[ProgressBar] = []
var _hp_bar: ProgressBar
var _hp_value: Label
var _stats_component: StatsComponent


func _ready() -> void:
	_collect_rows()
	_hp_bar = get_node_or_null("Root/VBox/HP/BarArea/Content/Bar") as ProgressBar
	_hp_value = get_node_or_null("Root/VBox/HP/BarArea/Content/Value") as Label
	_bind_hp()

	if needs_component == null:
		needs_component = _find_component()
	if needs_component == null:
		push_warning("NeedsHUD: NeedsComponent tidak ditemukan.")
		return

	var max_need := needs_component.get_config().max_value
	for bar in _bars:
		if bar != null:
			bar.max_value = max_need

	needs_component.value_changed.connect(_on_value_changed)
	needs_component.tier_changed.connect(_on_tier_changed)

	for need in _bars.size():
		_refresh(need, needs_component.get_value(need), needs_component.get_tier(need))


func _collect_rows() -> void:
	for path in ROW_PATHS:
		var row := get_node_or_null(path)
		if row == null:
			push_warning("NeedsHUD: baris '%s' tidak ditemukan." % path)
			continue
		_bars.append(row.get_node_or_null("BarArea/Content/Bar") as ProgressBar)
		_value_labels.append(row.get_node_or_null("BarArea/Content/Value") as Label)


func _bind_hp() -> void:
	if _hp_bar == null:
		return
	var tree := get_tree()
	if tree == null:
		return
	var player := tree.get_first_node_in_group(PLAYER_GROUP)
	if player == null:
		return
	_stats_component = player.get("stats") as StatsComponent
	if _stats_component == null:
		return
	if not _stats_component.hp_changed.is_connected(_on_hp_changed):
		_stats_component.hp_changed.connect(_on_hp_changed)
	if not _stats_component.stats_changed.is_connected(_on_stats_changed):
		_stats_component.stats_changed.connect(_on_stats_changed)
	_on_hp_changed(_stats_component.current_hp, _stats_component.get_max_hp())


func _on_stats_changed() -> void:
	if _stats_component != null:
		_on_hp_changed(_stats_component.current_hp, _stats_component.get_max_hp())


func _on_hp_changed(current: float, max_hp: float) -> void:
	if _hp_bar == null:
		return
	var safe_max := maxf(max_hp, 1.0)
	_hp_bar.max_value = safe_max
	UiMotion.tween_bar(_hp_bar, current)
	if _hp_value != null:
		_hp_value.text = "%d / %d" % [int(roundf(current)), int(roundf(safe_max))]
		var low := max_hp > 0.0 and (current / max_hp) <= 0.3
		_hp_value.add_theme_color_override("font_color", WARNING_TEXT if low else NORMAL_TEXT)


func _find_component() -> NeedsComponent:
	var tree := get_tree()
	if tree == null:
		return null
	var candidate := tree.get_first_node_in_group(PLAYER_GROUP)
	if candidate == null:
		return null
	return candidate.get_node_or_null(COMPONENT_NAME) as NeedsComponent


func _on_value_changed(need: int, value: float) -> void:
	_refresh(need, value, needs_component.get_tier(need))


func _on_tier_changed(need: int, _tier: int) -> void:
	_refresh(need, needs_component.get_value(need), needs_component.get_tier(need))


func _refresh(need: int, value: float, tier: int) -> void:
	if need < 0 or need >= _bars.size():
		return

	var bar := _bars[need]
	var label := _value_labels[need]
	if bar == null:
		return

	var is_warning := tier != NeedsComponent.Tier.NORMAL
	var text_color := WARNING_TEXT if is_warning else NORMAL_TEXT

	UiMotion.tween_bar(bar, value)
	if label != null:
		label.text = "%d / %d" % [int(roundf(value)), int(roundf(bar.max_value))]
		label.add_theme_color_override("font_color", text_color)
