extends GutTest

## Mission 7 / Phase 4: ChestPanel.

class StubBag extends Node:
	var locked := false
	var open := false
	func set_locked(value: bool) -> void: locked = value
	func is_locked() -> bool: return locked
	func toggle_panel() -> void:
		if not locked:
			open = not open
	func is_open() -> bool: return open

class StubChest extends Node2D:
	signal interaction_requested(interactor)
	signal destroyed
	var component: ChestComponent
	func get_component() -> ChestComponent:
		return component


func _make_chest() -> StubChest:
	var chest := StubChest.new()
	var component := ChestComponent.new()
	add_child_autofree(component)
	chest.component = component
	add_child_autofree(chest)
	return chest


func _make_player() -> Node2D:
	var player := Node2D.new()
	add_child_autofree(player)
	var inv := InventoryComponent.new()
	inv.name = "InventoryComponent"
	player.add_child(inv)
	return player


func _make_panel(chest: StubChest, player: Node2D) -> ChestPanel:
	var panel := ChestPanel.new()
	add_child_autofree(panel)
	panel.setup(chest, player.get_node("InventoryComponent") as InventoryComponent, player)
	return panel


func test_open_and_close_with_bag_lock() -> void:
	var chest := _make_chest()
	var player := _make_player()
	var bag := StubBag.new()
	add_child_autofree(bag)
	var panel := _make_panel(chest, player)
	panel.bag_panel = bag
	watch_signals(panel)

	assert_true(panel.open_for(chest, panel.inventory, player))
	assert_true(panel.is_open())
	assert_true(bag.is_locked(), "tas dikunci saat peti terbuka")
	bag.toggle_panel()
	assert_false(bag.is_open(), "toggle tas diabaikan")

	panel.close()
	assert_false(panel.is_open())
	assert_false(bag.is_locked())
	assert_signal_emitted(panel, "closed")


func test_move_chest_to_bag_partial_fit() -> void:
	var chest := _make_chest()
	var player := _make_player()
	var inv := player.get_node("InventoryComponent") as InventoryComponent
	inv.add_item(ItemCatalog.STONE, 12)
	chest.component.add_item(ItemCatalog.STONE, 15)
	var panel := _make_panel(chest, player)
	panel.open_for(chest, inv, player)

	panel._on_chest_slot(0)
	var moved := inv.count_of(ItemCatalog.STONE)
	assert_gt(moved, 12, "sebagian pindah ke tas")
	assert_eq(moved + chest.component.count_of(ItemCatalog.STONE), 27, "tidak ada item hilang")


func test_move_bag_to_chest() -> void:
	var chest := _make_chest()
	var player := _make_player()
	var inv := player.get_node("InventoryComponent") as InventoryComponent
	inv.add_item(ItemCatalog.STONE, 5)
	var panel := _make_panel(chest, player)
	panel.open_for(chest, inv, player)

	panel._on_bag_slot(0)
	assert_eq(chest.component.count_of(ItemCatalog.STONE), 5)


func test_take_all_with_full_bag() -> void:
	var chest := _make_chest()
	var player := _make_player()
	var inv := player.get_node("InventoryComponent") as InventoryComponent
	for index in inv.get_capacity():
		inv.add_item(ItemCatalog.STONE, 20)
	chest.component.add_item(ItemCatalog.WOOD, 5)
	var panel := _make_panel(chest, player)
	panel.open_for(chest, inv, player)

	panel.take_all()
	assert_eq(chest.component.count_of(ItemCatalog.WOOD), 5, "tas penuh -> tidak ada yang pindah")


func _make_mouse_click(button_index: MouseButton, shift: bool = false) -> InputEventMouseButton:
	var click := InputEventMouseButton.new()
	click.button_index = button_index
	click.pressed = true
	click.shift_pressed = shift
	return click


func test_shift_left_click_quick_moves_items_both_ways() -> void:
	var chest := _make_chest()
	var player := _make_player()
	var inv := player.get_node("InventoryComponent") as InventoryComponent
	inv.add_item(ItemCatalog.STONE, 5)
	var panel := _make_panel(chest, player)
	panel.open_for(chest, inv, player)

	var button := panel.get_node("Root/ChestGrid").get_child(0) as Button
	var shift_click := _make_mouse_click(MOUSE_BUTTON_LEFT, true)
	panel.call(&"_on_slot_input", shift_click, button, 0, false)
	assert_eq(chest.component.count_of(ItemCatalog.STONE), 5, "Shift+klik kiri tas menyimpan cepat ke peti")
	assert_eq(inv.count_of(ItemCatalog.STONE), 0)

	panel.call(&"_on_slot_input", shift_click, button, 0, true)
	assert_eq(inv.count_of(ItemCatalog.STONE), 5, "Shift+klik kiri peti mengambil cepat ke tas")
	assert_eq(chest.component.count_of(ItemCatalog.STONE), 0)


func test_right_click_splits_half_and_places_one_minecraft_style() -> void:
	var chest := _make_chest()
	var player := _make_player()
	var inv := player.get_node("InventoryComponent") as InventoryComponent
	chest.component.add_item(ItemCatalog.WOOD, 5)
	var panel := _make_panel(chest, player)
	panel.open_for(chest, inv, player)

	var button := panel.get_node("Root/ChestGrid").get_child(0) as Button
	var rclick := _make_mouse_click(MOUSE_BUTTON_RIGHT)
	var lclick := _make_mouse_click(MOUSE_BUTTON_LEFT)

	# Klik kanan pada stack 5 di peti -> ambil setengah (ceil = 3), sisa 2 di peti.
	panel.call(&"_on_slot_input", rclick, button, 0, true)
	assert_not_null(panel.get_held_stack())
	assert_eq(panel.get_held_stack().count, 3, "klik kanan ambil setengah (dibulatkan ke atas)")
	assert_eq(chest.component.get_slot_count(0), 2, "sisa setengah tetap di peti")

	# Klik kanan pada slot tas 0 -> taruh 1, kursor sisa 2.
	panel.call(&"_on_slot_input", rclick, button, 0, false)
	assert_eq(inv.get_slot_count(0), 1, "klik kanan menaruh 1 ke slot kosong")
	assert_eq(panel.get_held_stack().count, 2, "kursor berkurang 1")

	# Klik kanan lagi di slot tas 0 -> tambah 1 jadi 2, kursor sisa 1.
	panel.call(&"_on_slot_input", rclick, button, 0, false)
	assert_eq(inv.get_slot_count(0), 2, "klik kanan lagi menambah 1 ke stack sama")
	assert_eq(panel.get_held_stack().count, 1)

	# Klik kiri di slot tas 1 -> taruh sisa semua (1), kursor kosong.
	panel.call(&"_on_slot_input", lclick, button, 1, false)
	assert_eq(inv.get_slot_count(1), 1, "klik kiri menaruh seluruh sisa di kursor")
	assert_null(panel.get_held_stack(), "kursor kosong setelah semua ditaruh")
	assert_eq(inv.count_of(ItemCatalog.WOOD) + chest.component.count_of(ItemCatalog.WOOD), 5, "total item tetap 5")


func test_left_click_picks_all_merges_and_swaps() -> void:
	var chest := _make_chest()
	var player := _make_player()
	var inv := player.get_node("InventoryComponent") as InventoryComponent
	chest.component.add_item(ItemCatalog.WOOD, 4)
	inv.add_item(ItemCatalog.STONE, 3)
	var panel := _make_panel(chest, player)
	panel.open_for(chest, inv, player)

	var button := panel.get_node("Root/ChestGrid").get_child(0) as Button
	var lclick := _make_mouse_click(MOUSE_BUTTON_LEFT)

	# Klik kiri peti slot 0 -> ambil seluruh stack (4 kayu).
	panel.call(&"_on_slot_input", lclick, button, 0, true)
	assert_eq(chest.component.get_slot_count(0), 0)
	assert_eq(panel.get_held_stack().count, 4)
	assert_same(panel.get_held_stack().item, ItemCatalog.WOOD)

	# Klik kiri tas slot 0 (berisi 3 batu) -> tukar! Tas dapat 4 kayu, kursor pegang 3 batu.
	panel.call(&"_on_slot_input", lclick, button, 0, false)
	assert_same(inv.get_slot_item(0), ItemCatalog.WOOD)
	assert_eq(inv.get_slot_count(0), 4)
	assert_not_null(panel.get_held_stack())
	assert_same(panel.get_held_stack().item, ItemCatalog.STONE)
	assert_eq(panel.get_held_stack().count, 3)

	# Klik kiri peti slot 0 -> taruh 3 batu ke peti.
	panel.call(&"_on_slot_input", lclick, button, 0, true)
	assert_null(panel.get_held_stack())
	assert_same(chest.component.get_slot_item(0), ItemCatalog.STONE)
	assert_eq(chest.component.get_slot_count(0), 3)


func test_closing_panel_returns_held_item_without_loss() -> void:
	var chest := _make_chest()
	var player := _make_player()
	var inv := player.get_node("InventoryComponent") as InventoryComponent
	chest.component.add_item(ItemCatalog.WOOD, 6)
	var panel := _make_panel(chest, player)
	panel.open_for(chest, inv, player)

	var button := panel.get_node("Root/ChestGrid").get_child(0) as Button
	panel.call(&"_on_slot_input", _make_mouse_click(MOUSE_BUTTON_RIGHT), button, 0, true)
	assert_eq(panel.get_held_stack().count, 3)
	assert_eq(chest.component.count_of(ItemCatalog.WOOD), 3)

	panel.close()
	assert_null(panel.get_held_stack(), "kursor dibersihkan saat tutup")
	assert_eq(chest.component.count_of(ItemCatalog.WOOD), 6, "item di kursor dikembalikan ke peti")


func test_bag_weight_limit_enforced_when_placing_from_cursor() -> void:
	var chest := _make_chest()
	var player := _make_player()
	var inv := player.get_node("InventoryComponent") as InventoryComponent
	# Isi tas sampai penuh beratnya (30 kg).
	for _i in 20:
		inv.add_item(ItemCatalog.STONE, 20)
	var before_bag := inv.count_of(ItemCatalog.STONE)
	chest.component.add_item(ItemCatalog.STONE, 5)
	var panel := _make_panel(chest, player)
	panel.open_for(chest, inv, player)

	var button := panel.get_node("Root/ChestGrid").get_child(0) as Button
	panel.call(&"_on_slot_input", _make_mouse_click(MOUSE_BUTTON_LEFT), button, 0, true)
	assert_eq(panel.get_held_stack().count, 5)

	# Coba taruh 1 ke slot tas kosong saat berat sudah penuh -> ditolak.
	var empty_slot := -1
	for idx in inv.get_capacity():
		if inv.is_slot_empty(idx):
			empty_slot = idx
			break
	if empty_slot >= 0:
		panel.call(&"_on_slot_input", _make_mouse_click(MOUSE_BUTTON_RIGHT), button, empty_slot, false)
		assert_eq(inv.count_of(ItemCatalog.STONE), before_bag, "batas berat tas tetap ditegakkan")
		assert_eq(panel.get_held_stack().count, 5, "item tetap di kursor bila tas kelebihan berat")
	panel.close()
	assert_eq(chest.component.count_of(ItemCatalog.STONE), 5, "item kembali ke peti saat tutup")


func test_store_all_deposits_every_bag_stack() -> void:
	var chest := _make_chest()
	var player := _make_player()
	var inv := player.get_node("InventoryComponent") as InventoryComponent
	inv.add_item(ItemCatalog.WOOD, 4)
	inv.add_item(ItemCatalog.STONE, 3)
	var panel := _make_panel(chest, player)
	panel.open_for(chest, inv, player)

	panel.store_all()
	assert_eq(chest.component.count_of(ItemCatalog.WOOD), 4)
	assert_eq(chest.component.count_of(ItemCatalog.STONE), 3)
	assert_eq(inv.count_of(ItemCatalog.WOOD), 0)


func test_auto_close_on_destruction_and_distance() -> void:
	var chest := _make_chest()
	var player := _make_player()
	var panel := _make_panel(chest, player)
	panel.open_for(chest, panel.inventory, player)

	player.global_position = Vector2(500.0, 0.0)
	panel._process(0.016)
	assert_false(panel.is_open(), "menjauh > 120 px menutup panel")

	player.global_position = Vector2.ZERO
	panel.open_for(chest, panel.inventory, player)
	chest.free()
	panel._process(0.016)
	assert_false(panel.is_open(), "peti hancur menutup panel")
