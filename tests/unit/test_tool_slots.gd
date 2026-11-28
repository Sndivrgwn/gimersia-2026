extends GutTest

## Tes bagian Alat (ToolSlot) di BagPanel:
## - Alat yang ada di tas bisa dipasang dengan klik kanan di BagSlot atau drag-drop ke ToolSlot.
## - Alat yang terpasang bisa dilepas kembali ke tas dengan klik kanan atau drag-drop ke BagSlot.
## - Drop item yang salah ke ToolSlot ditolak.

const InventoryComponentScript = preload("res://src/components/inventory/inventory_component.gd")
const PLAYER_SCENE: PackedScene = preload("res://src/entities/player/player.tscn")
const BAG_PANEL_SCENE: PackedScene = preload("res://src/ui/panels/inventory/bag_panel.tscn")

var player: Player
var inventory: InventoryComponentScript
var panel


func before_each() -> void:
	player = PLAYER_SCENE.instantiate() as Player
	player.add_to_group(&"player")
	add_child_autofree(player)
	(player.get_node("NeedsComponent") as NeedsComponent).set_process(false)

	inventory = InventoryComponentScript.new()
	inventory.name = "InventoryComponent"
	inventory.setup(player)
	player.add_child(inventory)
	inventory.set_process(false)

	panel = BAG_PANEL_SCENE.instantiate()
	panel.inventory = inventory
	add_child_autofree(panel)


func test_bag_panel_has_tool_slots_for_axe_and_pickaxe() -> void:
	var tool_slots: Array = panel.get_tool_slots()
	assert_eq(tool_slots.size(), 2, "bagian Alat menampilkan Kapak Batu & Beliung Batu")
	assert_same(tool_slots[0].expected_item, ItemCatalog.STONE_AXE)
	assert_same(tool_slots[1].expected_item, ItemCatalog.STONE_PICKAXE)
	assert_false(tool_slots[0].is_equipped())
	assert_false(tool_slots[1].is_equipped())


func test_right_click_bag_slot_equips_tool_and_removes_from_bag() -> void:
	inventory.add_item(ItemCatalog.STONE_AXE, 1)
	var bag_slot: BagSlot = panel.get_slots()[0]
	var axe_slot: PanelContainer = panel.get_tool_slots()[0]

	var rclick := InputEventMouseButton.new()
	rclick.button_index = MOUSE_BUTTON_RIGHT
	rclick.pressed = true
	bag_slot._gui_input(rclick)

	assert_true(inventory.has_tool(ItemCatalog.STONE_AXE), "klik kanan di tas memasang Kapak Batu")
	assert_true(inventory.is_slot_empty(0), "Kapak Batu pindah dari slot tas ke slot Alat")
	assert_true(axe_slot.is_equipped())

	# Klik kanan di ToolSlot melepas kembali ke tas.
	axe_slot._gui_input(rclick)
	assert_false(inventory.has_tool(ItemCatalog.STONE_AXE), "klik kanan di slot Alat melepas ke tas")
	assert_true(inventory.has_item(ItemCatalog.STONE_AXE), "Kapak Batu kembali ke tas")
	assert_false(axe_slot.is_equipped())


func test_drag_drop_between_bag_slot_and_tool_slot() -> void:
	inventory.add_item(ItemCatalog.STONE_PICKAXE, 1)
	inventory.add_item(ItemCatalog.WOOD, 2)
	var pickaxe_bag: BagSlot = panel.get_slots()[0]
	var wood_bag: BagSlot = panel.get_slots()[1]
	var empty_bag: BagSlot = panel.get_slots()[3]
	var axe_slot: PanelContainer = panel.get_tool_slots()[0]
	var pickaxe_slot: PanelContainer = panel.get_tool_slots()[1]

	# Drop kayu atau beliung ke slot kapak harus ditolak.
	var wood_drag: Variant = wood_bag._get_drag_data(Vector2.ZERO)
	assert_false(axe_slot._can_drop_data(Vector2.ZERO, wood_drag), "slot Alat menolak non-alat")
	var pickaxe_drag: Variant = pickaxe_bag._get_drag_data(Vector2.ZERO)
	assert_false(axe_slot._can_drop_data(Vector2.ZERO, pickaxe_drag), "slot Kapak menolak Beliung")

	# Drop beliung ke slot beliung -> terpasang.
	assert_true(pickaxe_slot._can_drop_data(Vector2.ZERO, pickaxe_drag))
	pickaxe_slot._drop_data(Vector2.ZERO, pickaxe_drag)
	assert_true(inventory.has_tool(ItemCatalog.STONE_PICKAXE))
	assert_true(inventory.is_slot_empty(0))

	# Drag balik dari slot beliung ke slot tas kosong -> dilepas ke slot itu.
	var tool_drag: Variant = pickaxe_slot._get_drag_data(Vector2.ZERO)
	assert_not_null(tool_drag)
	assert_true(empty_bag._can_drop_data(Vector2.ZERO, tool_drag))
	empty_bag._drop_data(Vector2.ZERO, tool_drag)
	assert_false(inventory.has_tool(ItemCatalog.STONE_PICKAXE))
	assert_same(inventory.get_slot_item(3), ItemCatalog.STONE_PICKAXE, "alat kembali ke slot tas tujuan")
