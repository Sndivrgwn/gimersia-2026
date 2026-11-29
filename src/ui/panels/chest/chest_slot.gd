class_name ChestSlot
extends PanelContainer

## Satu kotak slot di ChestPanel (untuk peti maupun cermin tas).
## Tampilan (9-patch, font, badge) diatur di chest_slot.tscn.

signal slot_input(event: InputEvent, slot_control: Control, index: int, from_chest: bool)

const TOOLTIP_SCENE: PackedScene = preload("res://src/ui/panels/inventory/item_tooltip.tscn")

@export var hover_style: StyleBox

var slot_index: int = 0
var from_chest: bool = true

var _normal_style: StyleBox
var _item: ItemDefinition
var _count: int = 0

@onready var _icon: TextureRect = $Icon
@onready var _dummy: Label = $DummyIcon
@onready var _count_badge: PanelContainer = $BadgeLayer/CountBadge
@onready var _count_label: Label = $BadgeLayer/CountBadge/Count


func _ready() -> void:
	_normal_style = get_theme_stylebox(&"panel")
	mouse_entered.connect(_set_hover.bind(true))
	mouse_exited.connect(_set_hover.bind(false))
	focus_entered.connect(_set_hover.bind(true))
	focus_exited.connect(_set_hover.bind(false))


func _set_hover(hovered: bool) -> void:
	if hover_style == null or _normal_style == null:
		return
	add_theme_stylebox_override(&"panel", hover_style if hovered else _normal_style)


func set_stack(stack: ItemStack) -> void:
	_item = stack.item if stack != null and not stack.is_empty() else null
	_count = stack.count if stack != null and not stack.is_empty() else 0
	var empty := _item == null or _count <= 0

	if _count_badge != null:
		_count_badge.visible = not empty
	if _count_label != null:
		_count_label.text = "" if empty else "x %d" % _count

	var tex: Texture2D = null if empty else _item.get_icon()
	if _icon != null:
		_icon.texture = tex
		_icon.visible = tex != null
	if _dummy != null:
		_dummy.visible = not empty and tex == null
		_dummy.text = "" if empty or tex != null else _item.display_name.left(1).to_upper()

	tooltip_text = "" if empty else BagSlot.describe_item(_item)


func _gui_input(event: InputEvent) -> void:
	slot_input.emit(event, self, slot_index, from_chest)


func _make_custom_tooltip(_for_text: String) -> Object:
	if _item == null or _count <= 0:
		return null
	var tip := TOOLTIP_SCENE.instantiate() as ItemTooltip
	tip.show_item(_item, _count)
	return tip
