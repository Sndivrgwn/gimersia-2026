class_name ChestPanel
extends CanvasLayer

## Mission 7: panel peti 24 slot + cermin tas 12 slot. Tidak mem-pause.
## Tampilan UI (9-patch, font Nunito, tombol, layout) diatur di chest_panel.tscn
## dan chest_slot.tscn.

signal closed

const CLOSE_DISTANCE := 120.0
const CHEST_GROUP := &"camp_structure"
const CHEST_PANEL_SCENE_PATH := "res://src/ui/panels/chest/chest_panel.tscn"
const CHEST_SLOT_SCENE: PackedScene = preload("res://src/ui/panels/chest/chest_slot.tscn")
const ChestSlotScript := preload("res://src/ui/panels/chest/chest_slot.gd")
const FONT_BOLD: FontFile = preload("res://assets/fonts/nunito/Nunito-Bold.ttf")
const UiMotion := preload("res://src/ui/fx/ui_motion.gd")

@export var chest: Node
@export var inventory: InventoryComponent
@export var player: Node2D
@export var bag_panel: Node

var _open: bool = false
var _connected_chests: Dictionary = {}
var _chest_grid: GridContainer
var _bag_grid: GridContainer
var _title: Label
var _bag_label: Label
var _hint: Label
var _take_all_btn: Button
var _store_all_btn: Button
var _close_btn: Button
var _built: bool = false
var _held: ItemStack = null
var _held_from_chest: bool = false
var _held_source_index: int = -1
var _cursor_preview: PanelContainer
var _cursor_icon: TextureRect
var _cursor_label: Label


func _ready() -> void:
	layer = 21
	visible = false
	_ensure_scene_ui()
	_bind_ui()
	_populate_slots()
	_build_cursor_preview()
	_built = true


func _process(_delta: float) -> void:
	_scan_chests()
	if not _open:
		return
	if chest == null or not is_instance_valid(chest):
		close()
		return
	if player != null and chest is Node2D and player.is_inside_tree():
		if (chest as Node2D).global_position.distance_to(player.global_position) > CLOSE_DISTANCE:
			close()
			return
	_update_cursor_position()


func _unhandled_input(event: InputEvent) -> void:
	if not _open:
		return
	if event.is_action_pressed(&"ui_cancel") and _held != null and not _held.is_empty():
		_return_held()
		refresh()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(InputSetup.INTERACT):
		close()
		get_viewport().set_input_as_handled()


func setup(p_chest: Node, p_inventory: InventoryComponent, p_player: Node2D, p_bag_panel: Node = null) -> void:
	chest = p_chest
	inventory = p_inventory
	player = p_player
	bag_panel = p_bag_panel
	_connect_chest(p_chest)


func _ui_root() -> Control:
	return get_node_or_null("Root") as Control


func open_for(p_chest: Node, p_inventory: InventoryComponent, p_player: Node2D) -> bool:
	if p_chest == null:
		return false
	_return_held()
	setup(p_chest, p_inventory, p_player, bag_panel)
	_open = true
	visible = true
	UiMotion.pop_in(_ui_root())
	UiBackStack.register(self)
	if bag_panel != null and bag_panel.has_method(&"set_locked"):
		bag_panel.set_locked(true)
	refresh()
	if _chest_grid != null and _chest_grid.get_child_count() > 0:
		(_chest_grid.get_child(0) as Control).grab_focus()
	return true


func close() -> void:
	_return_held()
	if not _open:
		visible = false
		return
	_open = false
	UiBackStack.unregister(self)
	if bag_panel != null and bag_panel.has_method(&"set_locked"):
		bag_panel.set_locked(false)
	closed.emit()
	UiMotion.pop_out(_ui_root(), func() -> void:
		if not _open:
			visible = false
	)


func is_open() -> bool:
	return _open


func get_held_stack() -> ItemStack:
	return _held


func get_chest_slots() -> Array[ItemStack]:
	var component := _component()
	return component.get_slots() if component != null else []


func get_bag_slots() -> Array[ItemStack]:
	return inventory.get_slots() if inventory != null else []


func take_all() -> void:
	_return_held()
	var component := _component()
	if component == null or inventory == null:
		return
	for index in component.get_capacity():
		if component.is_slot_empty(index):
			continue
		component.move_to_bag(index, inventory)
	refresh()


## Pindahkan seluruh isi tas ke peti (sisa yang tidak muat tetap di tas).
func store_all() -> void:
	_return_held()
	var component := _component()
	if component == null or inventory == null:
		return
	var moved_any := true
	var guard := 0
	while moved_any and guard < 50:
		moved_any = false
		guard += 1
		for index in inventory.get_capacity():
			if inventory.is_slot_empty(index):
				continue
			if component.move_from_bag(inventory, index):
				moved_any = true
	refresh()


func refresh() -> void:
	if not _built:
		return
	var component := _component()
	if component == null:
		_refresh_cursor_preview()
		return

	var used := 0
	for stack in component.get_slots():
		if stack != null and not stack.is_empty():
			used += 1
	if _title != null:
		_title.text = "Peti (%d/%d slot)" % [used, component.get_capacity()]

	if _hint != null:
		if _held != null and not _held.is_empty() and _held.item != null:
			_hint.text = "Memegang %s x%d — Klik kiri: taruh semua · Klik kanan: taruh 1 · Esc: kembalikan" % [
				_held.item.display_name,
				_held.count,
			]
		else:
			_hint.text = "Klik kiri: ambil/taruh semua · Klik kanan: ambil setengah / taruh 1 · Shift+Klik: pindah cepat"

	var chest_slots := component.get_slots()
	for index in _chest_grid.get_child_count():
		var slot := _chest_grid.get_child(index) as ChestSlotScript
		if slot != null:
			slot.set_stack(chest_slots[index] as ItemStack if index < chest_slots.size() else null)

	if inventory != null:
		var bag_slots := inventory.get_slots()
		var bag_used := 0
		for stack in bag_slots:
			if stack != null and not stack.is_empty():
				bag_used += 1
		if _bag_label != null:
			_bag_label.text = "Tas (%d/%d)" % [bag_used, inventory.get_capacity()]
		for index in _bag_grid.get_child_count():
			var slot := _bag_grid.get_child(index) as ChestSlotScript
			if slot != null:
				slot.set_stack(bag_slots[index] as ItemStack if index < bag_slots.size() else null)

	_refresh_cursor_preview()


# --- Internal ---------------------------------------------------------------

func _ensure_scene_ui() -> void:
	if has_node("Root"):
		return
	var packed := ResourceLoader.load(CHEST_PANEL_SCENE_PATH) as PackedScene
	if packed == null:
		return
	var instance := packed.instantiate()
	var root_node := instance.get_node_or_null("Root")
	if root_node != null:
		instance.remove_child(root_node)
		_reown(root_node, instance, null)
		add_child(root_node)
		_reown(root_node, null, self)
	instance.free()


func _reown(node: Node, old_owner: Node, new_owner: Node) -> void:
	if node.owner == old_owner:
		node.owner = new_owner
	for child in node.get_children():
		_reown(child, old_owner, new_owner)


func _bind_ui() -> void:
	_title = get_node_or_null("%Title") as Label
	_bag_label = get_node_or_null("%BagLabel") as Label
	_chest_grid = get_node_or_null("%ChestGrid") as GridContainer
	_bag_grid = get_node_or_null("%BagGrid") as GridContainer
	_hint = get_node_or_null("%Hint") as Label
	_take_all_btn = get_node_or_null("%TakeAll") as Button
	_store_all_btn = get_node_or_null("%StoreAll") as Button
	_close_btn = get_node_or_null("%Close") as Button

	if _take_all_btn != null and not _take_all_btn.pressed.is_connected(take_all):
		_take_all_btn.pressed.connect(take_all)
	if _store_all_btn != null and not _store_all_btn.pressed.is_connected(store_all):
		_store_all_btn.pressed.connect(store_all)
	if _close_btn != null and not _close_btn.pressed.is_connected(close):
		_close_btn.pressed.connect(close)


func _populate_slots() -> void:
	if _chest_grid != null:
		for child in _chest_grid.get_children():
			_chest_grid.remove_child(child)
			child.free()
		for index in 24:
			var slot := CHEST_SLOT_SCENE.instantiate() as ChestSlotScript
			slot.slot_index = index
			slot.from_chest = true
			slot.slot_input.connect(_on_slot_input)
			_chest_grid.add_child(slot)

	if _bag_grid != null:
		for child in _bag_grid.get_children():
			_bag_grid.remove_child(child)
			child.free()
		for index in 12:
			var slot := CHEST_SLOT_SCENE.instantiate() as ChestSlotScript
			slot.slot_index = index
			slot.from_chest = false
			slot.slot_input.connect(_on_slot_input)
			_bag_grid.add_child(slot)


func _component() -> ChestComponent:
	if chest == null or not is_instance_valid(chest) or not chest.has_method(&"get_component"):
		return null
	return chest.get_component() as ChestComponent


func _scan_chests() -> void:
	var tree := get_tree()
	if tree == null:
		return
	for node in tree.get_nodes_in_group(CHEST_GROUP):
		if node is Chest:
			_connect_chest(node)


func _connect_chest(node: Node) -> void:
	if not (node is Chest) or not is_instance_valid(node):
		return
	var id := node.get_instance_id()
	if _connected_chests.has(id):
		return
	_connected_chests[id] = true
	if not node.interaction_requested.is_connected(_on_chest_interaction):
		node.interaction_requested.connect(_on_chest_interaction.bind(node))


func _on_chest_interaction(interactor: Node, source: Chest = null) -> void:
	if inventory == null and interactor != null and interactor.has_method(&"get_inventory"):
		inventory = interactor.get_inventory() as InventoryComponent
	if player == null and interactor != null:
		player = interactor.get_parent() as Node2D
	var target: Node = source if source != null and is_instance_valid(source) else null
	if target == null:
		target = chest if _open and chest is Chest else _sender_chest(interactor)
	if target == null:
		return
	open_for(target, inventory, player)


## Peti terdekat dari pemain (fallback bila sinyal tidak membawa peti).
func _sender_chest(interactor: Node) -> Node:
	var tree := get_tree()
	if tree == null:
		return null
	var origin := Vector2.ZERO
	if player != null and is_instance_valid(player):
		origin = player.global_position
	elif interactor != null and interactor.get_parent() is Node2D:
		origin = (interactor.get_parent() as Node2D).global_position
	var best: Chest = null
	var best_distance := INF
	for node in tree.get_nodes_in_group(CHEST_GROUP):
		if not (node is Chest):
			continue
		var candidate := node as Chest
		var distance := origin.distance_to(candidate.global_position)
		if distance < best_distance:
			best_distance = distance
			best = candidate
	return best


func _on_chest_slot(index: int) -> void:
	var component := _component()
	if component == null or inventory == null:
		return
	component.move_to_bag(index, inventory)
	refresh()


func _on_bag_slot(index: int) -> void:
	var component := _component()
	if component == null or inventory == null:
		return
	component.move_from_bag(inventory, index)
	refresh()


func _build_cursor_preview() -> void:
	_cursor_preview = PanelContainer.new()
	_cursor_preview.name = "CursorPreview"
	_cursor_preview.visible = false
	_cursor_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cursor_preview.z_index = 100

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.969, 0.945, 0.898, 0.96)
	style.border_color = Color(0.243, 0.153, 0.102, 0.9)
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(6.0)
	_cursor_preview.add_theme_stylebox_override(&"panel", style)

	var hbox := HBoxContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_theme_constant_override("separation", 6)
	_cursor_preview.add_child(hbox)

	_cursor_icon = TextureRect.new()
	_cursor_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cursor_icon.custom_minimum_size = Vector2(20.0, 20.0)
	_cursor_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cursor_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hbox.add_child(_cursor_icon)

	_cursor_label = Label.new()
	_cursor_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cursor_label.add_theme_font_override(&"font", FONT_BOLD)
	_cursor_label.add_theme_font_size_override("font_size", 12)
	_cursor_label.add_theme_color_override("font_color", Color(0.243, 0.153, 0.102, 1.0))
	hbox.add_child(_cursor_label)

	add_child(_cursor_preview)


func _refresh_cursor_preview() -> void:
	if _cursor_preview == null:
		return
	var active := _held != null and not _held.is_empty() and _held.item != null
	_cursor_preview.visible = active
	if not active:
		return
	var icon := _held.item.get_icon()
	_cursor_icon.texture = icon
	_cursor_icon.visible = icon != null
	_cursor_label.text = "%s x%d" % [_held.item.display_name, _held.count]
	_update_cursor_position()


func _update_cursor_position() -> void:
	if _cursor_preview == null or not _cursor_preview.visible:
		return
	var vp := get_viewport()
	if vp == null:
		return
	_cursor_preview.position = vp.get_mouse_position() + Vector2(14.0, 14.0)


func _return_held() -> void:
	if _held == null or _held.is_empty():
		_held = null
		_held_source_index = -1
		_refresh_cursor_preview()
		return

	var component := _component()
	if _held_source_index >= 0:
		if _held_from_chest and component != null:
			var cur := component.get_slot(_held_source_index)
			if cur == null or cur.is_empty() or (cur.item != null and cur.item.id == _held.item.id):
				_held = component.place_in_slot(_held_source_index, _held, -1)
		elif not _held_from_chest and inventory != null:
			var cur := inventory.get_slot(_held_source_index)
			if cur == null or cur.is_empty() or (cur.item != null and cur.item.id == _held.item.id):
				_held = inventory.place_in_slot(_held_source_index, _held, -1)

	if _held != null and not _held.is_empty():
		var remaining := _held.count
		if _held_from_chest:
			if component != null:
				remaining = component.add_item(_held.item, remaining)
			if remaining > 0 and inventory != null:
				inventory.add_or_drop(_held.item, remaining)
		else:
			if inventory != null:
				remaining = inventory.add_item(_held.item, remaining)
			if remaining > 0 and component != null:
				remaining = component.add_item(_held.item, remaining)
			if remaining > 0 and inventory != null:
				inventory.add_or_drop(_held.item, remaining)

	_held = null
	_held_source_index = -1
	_refresh_cursor_preview()


func _handle_slot_click(index: int, from_chest: bool, button_index: int) -> void:
	var component := _component()
	if from_chest and component == null:
		return
	if not from_chest and inventory == null:
		return

	if _held == null or _held.is_empty():
		var stack := component.get_slot(index) if from_chest else inventory.get_slot(index)
		if stack == null or stack.is_empty():
			return
		var take_count := ceili(float(stack.count) / 2.0) if button_index == MOUSE_BUTTON_RIGHT else stack.count
		_held = component.take_from_slot(index, take_count) if from_chest else inventory.take_from_slot(index, take_count)
		_held_from_chest = from_chest
		_held_source_index = index
		refresh()
		return

	var amount := 1 if button_index == MOUSE_BUTTON_RIGHT else -1
	var previous := _held
	var result := component.place_in_slot(index, _held, amount) if from_chest else inventory.place_in_slot(index, _held, amount)
	if result == null or result.is_empty():
		_held = null
		_held_source_index = -1
	elif result != previous:
		_held = result
		_held_from_chest = from_chest
		_held_source_index = index
	else:
		_held = result
	refresh()


func _on_slot_input(event: InputEvent, _slot_control: Control, index: int, from_chest: bool) -> void:
	if event.is_action_pressed(&"ui_accept"):
		if get_viewport() != null:
			get_viewport().set_input_as_handled()
		if _held != null and not _held.is_empty():
			_handle_slot_click(index, from_chest, MOUSE_BUTTON_LEFT)
		elif from_chest:
			_on_chest_slot(index)
		else:
			_on_bag_slot(index)
		return
	var mouse := event as InputEventMouseButton
	if mouse == null or not mouse.pressed:
		return
	if mouse.button_index != MOUSE_BUTTON_LEFT and mouse.button_index != MOUSE_BUTTON_RIGHT:
		return
	if get_viewport() != null:
		get_viewport().set_input_as_handled()
	# Shift + klik kiri: pindah cepat seluruh stack antara peti dan tas.
	if mouse.button_index == MOUSE_BUTTON_LEFT and mouse.shift_pressed:
		if from_chest:
			_on_chest_slot(index)
		else:
			_on_bag_slot(index)
		return
	_handle_slot_click(index, from_chest, mouse.button_index)
