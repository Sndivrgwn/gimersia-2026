class_name ToolSlot
extends PanelContainer

## Satu slot alat (TOOL) di bagian "ALAT" pada tab Tas.
## Menampilkan pratinjau redup saat belum terpasang (agar pemain tahu alat apa
## yang bisa dipasang di sini), dan ikon penuh saat aktif. Mendukung drag-drop
## dua arah dengan BagSlot serta klik kanan untuk pasang/lepas.

const DRAG_TYPE := &"tool_slot"
const BAG_DRAG_TYPE := &"bag_slot"
const SLOT_NORMAL_PATH := "res://assets/textures/ui/05_slot/slot_item.png"
const SLOT_HOVER_PATH := "res://assets/textures/ui/05_slot/slot_item_selected.png"
const FONT_BOLD_PATH := "res://assets/fonts/nunito/Nunito-Bold.ttf"
const TOOLTIP_SCENE: PackedScene = preload("res://src/ui/panels/inventory/item_tooltip.tscn")

@export var expected_item: ItemDefinition
var inventory: InventoryComponent

var _normal_style: StyleBox
var _hover_style: StyleBox
var _icon: TextureRect
var _name_label: Label
var _status_label: Label
var _hovered: bool = false


func _ready() -> void:
	custom_minimum_size = Vector2(104.0, 94.0)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	_normal_style = _tex_box(SLOT_NORMAL_PATH)
	_hover_style = _tex_box(SLOT_HOVER_PATH)
	_build_ui()
	mouse_entered.connect(_set_hovered.bind(true))
	mouse_exited.connect(_set_hovered.bind(false))
	focus_entered.connect(_set_hovered.bind(true))
	focus_exited.connect(_set_hovered.bind(false))
	refresh()


func is_equipped() -> bool:
	return inventory != null and expected_item != null and inventory.has_tool(expected_item)


func refresh() -> void:
	var equipped := is_equipped()
	var item := expected_item
	var icon_tex: Texture2D = item.get_icon() if item != null else null
	if _icon != null:
		_icon.texture = icon_tex
		_icon.visible = icon_tex != null
		_icon.modulate = Color.WHITE if equipped else Color(0.55, 0.48, 0.42, 0.42)
	if _name_label != null:
		_name_label.text = item.display_name if item != null else "-"
		_name_label.add_theme_color_override(
			"font_color",
			Color(0.22, 0.14, 0.09, 1.0) if equipped else Color(0.48, 0.40, 0.34, 0.85)
		)
	if _status_label != null:
		var in_bag := inventory != null and item != null and inventory.has_item(item)
		if equipped:
			_status_label.text = "Aktif"
			_status_label.add_theme_color_override("font_color", Color(0.18, 0.48, 0.22, 1.0))
		elif in_bag:
			_status_label.text = "Di tas"
			_status_label.add_theme_color_override("font_color", Color(0.68, 0.42, 0.12, 1.0))
		else:
			_status_label.text = "Kosong"
			_status_label.add_theme_color_override("font_color", Color(0.54, 0.46, 0.40, 0.78))
	if item != null:
		if equipped:
			tooltip_text = "%s (Terpasang)\nKlik kanan atau seret ke tas untuk melepas." % item.display_name
		else:
			tooltip_text = "Slot Alat: %s\nSeret %s ke sini atau klik kanan di tas untuk memakai." % [
				item.display_name,
				item.display_name,
			]
	else:
		tooltip_text = ""
	_apply_style()


func _make_custom_tooltip(_for_text: String) -> Object:
	if expected_item == null or not is_equipped():
		return null
	var tip := TOOLTIP_SCENE.instantiate() as ItemTooltip
	tip.show_item(expected_item, 1)
	return tip


# --- Drag & drop ------------------------------------------------------------

func _get_drag_data(_at_position: Vector2) -> Variant:
	if not is_equipped() or expected_item == null:
		return null
	_show_drag_preview(expected_item)
	return {
		"type": DRAG_TYPE,
		"item": expected_item,
	}


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	if inventory == null or expected_item == null or is_equipped():
		return false
	if typeof(data) != TYPE_DICTIONARY or data.get("type") != BAG_DRAG_TYPE:
		return false
	var source := int(data.get("index", -1))
	if source < 0 or source >= inventory.get_capacity():
		return false
	var item := inventory.get_slot_item(source)
	return item != null and item.id == expected_item.id


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	if not _can_drop_data(Vector2.ZERO, data):
		return
	var source := int(data.get("index", -1))
	inventory.equip_tool_from_slot(source)


# --- Mouse / Keyboard -------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_accept"):
		accept_event()
		_toggle_equip()
		return
	var mouse := event as InputEventMouseButton
	if mouse == null or not mouse.pressed:
		return
	if mouse.button_index != MOUSE_BUTTON_RIGHT:
		return
	accept_event()
	_toggle_equip()


func _toggle_equip() -> void:
	if inventory == null or expected_item == null:
		return
	if is_equipped():
		inventory.unequip_tool(expected_item)
		return
	for idx in inventory.get_capacity():
		var item := inventory.get_slot_item(idx)
		if item != null and item.id == expected_item.id:
			inventory.equip_tool_from_slot(idx)
			return


# --- Internal UI ------------------------------------------------------------

func _build_ui() -> void:
	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 2)
	add_child(vbox)

	_icon = TextureRect.new()
	_icon.name = "Icon"
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.custom_minimum_size = Vector2(30.0, 30.0)
	_icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	vbox.add_child(_icon)

	var font_bold := load(FONT_BOLD_PATH) as Font if ResourceLoader.exists(FONT_BOLD_PATH) else null

	_name_label = Label.new()
	_name_label.name = "Name"
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.add_theme_font_size_override("font_size", 11)
	if font_bold != null:
		_name_label.add_theme_font_override("font", font_bold)
	vbox.add_child(_name_label)

	_status_label = Label.new()
	_status_label.name = "Status"
	_status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.add_theme_font_size_override("font_size", 10)
	if font_bold != null:
		_status_label.add_theme_font_override("font", font_bold)
	vbox.add_child(_status_label)


func _set_hovered(value: bool) -> void:
	_hovered = value
	_apply_style()


func _apply_style() -> void:
	var use_hover := _hovered or is_equipped()
	var box := _hover_style if use_hover else _normal_style
	if box != null:
		add_theme_stylebox_override(&"panel", box)


func _tex_box(path: String) -> StyleBox:
	if not ResourceLoader.exists(path):
		return null
	var tex := load(path) as Texture2D
	if tex == null:
		return null
	var box := StyleBoxTexture.new()
	box.texture = tex
	box.texture_margin_left = 18.0
	box.texture_margin_top = 18.0
	box.texture_margin_right = 18.0
	box.texture_margin_bottom = 18.0
	box.content_margin_left = 8.0
	box.content_margin_top = 8.0
	box.content_margin_right = 8.0
	box.content_margin_bottom = 8.0
	return box


func _show_drag_preview(item: ItemDefinition) -> void:
	if not is_visible_in_tree():
		return
	var preview := PanelContainer.new()
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.968627, 0.945098, 0.898039, 1.0)
	style.border_color = Color(0.243137, 0.152941, 0.101961, 0.85)
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(6.0)
	preview.add_theme_stylebox_override(&"panel", style)
	var label := Label.new()
	label.text = item.display_name
	label.add_theme_font_size_override(&"font_size", 12)
	label.add_theme_color_override(&"font_color", Color(0.243137, 0.152941, 0.101961, 1.0))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview.add_child(label)
	set_drag_preview(preview)
