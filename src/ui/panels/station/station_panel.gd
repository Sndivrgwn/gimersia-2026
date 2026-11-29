class_name StationPanel
extends CanvasLayer

## Mission 10 Phase 2: panel stasiun (Meja Kerja / Api Unggun) dibuka dengan E.
## UI murni: semua aturan craft tetap di CraftingComponent.

signal opened(station: Node)
signal closed(station: Node)

const STATION_PANEL_SCENE_PATH := "res://src/ui/panels/station/station_panel.tscn"
const PLAYER_GROUP := &"player"
const UiMotion := preload("res://src/ui/fx/ui_motion.gd")
const CRAFTING_NAME := "CraftingComponent"
const WORKBENCH_TYPE := RecipeDefinition.Station.WORKBENCH
const CAMPFIRE_TYPE := RecipeDefinition.Station.CAMPFIRE
const COLD_REASON := "Api belum menyala - gesek batu dulu"
const FLINT_HINT := "Gesek batu: tekan E saat penanda di zona hijau"
const FUEL_TEXT := "Bahan bakar: %d/%d dtk"
const REFUEL_LABEL := "Isi Kayu"
const REFUEL_TOOLTIP := "Isi 2 kayu"
const FLINT_LABEL := "Gesek Batu"
const DIM_COLOR_NORMAL := Color(0.122, 0.082, 0.063, 0.55)
const DIM_COLOR_IGNITION := Color(0.04, 0.03, 0.02, 0.82)
const FRAME_MODULATE_NORMAL := Color.WHITE
const FRAME_MODULATE_IGNITION := Color(0.25, 0.25, 0.25, 1.0)
const ROW_SCENE_SCRIPT := preload("res://src/ui/panels/inventory/crafting_row.gd")
const ROW_ESTIMATED_HEIGHT := 112.0
const ROW_SEPARATION := 10.0
const MAX_SCROLL_HEIGHT_WORKBENCH := 360.0
const MAX_SCROLL_HEIGHT_CAMPFIRE := 260.0
const STATE_COLOR_READY := Color(0.22, 0.45, 0.24, 1.0)
const STATE_COLOR_COLD := Color(0.66, 0.26, 0.18, 1.0)

@export var crafting: CraftingComponent
@export var player: Node2D

var station: Node
var interactor: Node

var _root: Control
var _dim: ColorRect
var _frame: PanelContainer
var _title: Label
var _state: Label
var _close_btn: Button
var _campfire_box: PanelContainer
var _rows_box: VBoxContainer
var _recipes_scroll: ScrollContainer
var _empty_label: Label
var _rows: Array = []
var _progress: ProgressBar
var _status: Label
var _fuel_label: Label
var _fuel_bar: ProgressBar
var _refuel: Button
var _flint: Button
var _night_watch_btn: Button
var _fence_btn: Button
var _is_open: bool = false
var _last_cold: bool = false
var _connected_crafting: CraftingComponent


func _ready() -> void:
	layer = 22
	visible = false
	_ensure_scene_ui()
	_bind_ui()


# --- API --------------------------------------------------------------------

func open(p_station: Node, p_interactor: Node = null) -> bool:
	if p_station == null or not is_instance_valid(p_station):
		return false
	if interactor == null and p_interactor == null:
		return false
	station = p_station
	interactor = p_interactor
	if crafting == null:
		crafting = _find_crafting()
	if player == null:
		player = _find_player()
	_is_open = true
	visible = true
	UiMotion.pop_in(_root)
	_set_status("")
	_set_player_locked(true)
	UiBackStack.register(self)
	_connect_crafting()
	_connect_station_signals()
	rebuild()
	_refresh_ignition_dim()
	_focus_first_action()
	opened.emit(station)
	return true


func _focus_first_action() -> void:
	if _flint != null and _flint.visible and not _flint.disabled:
		_flint.grab_focus()
		return
	if _refuel != null and _refuel.visible and not _refuel.disabled:
		_refuel.grab_focus()
		return
	for row in _rows:
		if row != null and is_instance_valid(row) and row.has_method(&"is_craft_disabled") and not row.is_craft_disabled():
			for child in (row as Node).find_children("", "Button", true, false):
				var btn := child as Button
				if btn != null and not btn.disabled:
					btn.grab_focus()
					return


func close() -> void:
	if not _is_open:
		visible = false
		return
	_is_open = false
	_refresh_ignition_dim()
	_set_player_locked(false)
	UiBackStack.unregister(self)
	if crafting != null and crafting.get_active_station() == station:
		crafting.cancel_craft("Panel ditutup")
	_progress.visible = false
	closed.emit(station)
	UiMotion.pop_out(_root, func() -> void:
		if not _is_open:
			visible = false
	)


func is_open() -> bool:
	return _is_open


func _exit_tree() -> void:
	if _is_open:
		_set_player_locked(false)


## Dunia tetap berjalan; hanya input gerak pemain yang dikunci.
func _set_player_locked(locked: bool) -> void:
	if player != null and is_instance_valid(player) and player.has_method(&"set_input_locked"):
		player.call(&"set_input_locked", locked)


## Dipanggil _process dan tes.
func tick(delta: float) -> void:
	if not _is_open:
		return
	if delta <= 0.0:
		return
	if station == null or not is_instance_valid(station) or not station.is_inside_tree():
		close()
		return
	if get_tree() != null and get_tree().paused:
		close()
		return
	if player != null and is_instance_valid(player) and station is Node2D:
		var limit := _close_distance()
		if player.global_position.distance_to((station as Node2D).global_position) > limit:
			close()
			return
	_refresh_runtime()


func _process(delta: float) -> void:
	tick(delta)


func _unhandled_input(event: InputEvent) -> void:
	if not _is_open:
		return
	# Saat QTE gesek batu aktif, E adalah tombol strike dan Esc membatalkan
	# QTE di FireStarterController; jangan tutup panelnya dari sini.
	if _ignition_active() and (event.is_action_pressed(InputSetup.INTERACT) or event.is_action_pressed(&"ui_cancel")):
		return
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(InputSetup.INTERACT):
		close()
		get_viewport().set_input_as_handled()


func _ignition_active() -> bool:
	var tree := get_tree()
	if tree == null:
		return false
	var controller := tree.get_first_node_in_group(FireStarterController.GROUP) as FireStarterController
	return controller != null and controller.is_active()


# --- Read API (tes) ---------------------------------------------------------

func get_rows() -> Array:
	return _rows


func get_title_text() -> String:
	return "" if _title == null else _title.text


func get_status_text() -> String:
	return "" if _status == null else _status.text


func get_progress() -> ProgressBar:
	return _progress


func get_refuel_button() -> Button:
	return _refuel


func get_flint_button() -> Button:
	return _flint


func get_night_watch_button() -> Button:
	return _night_watch_btn


func get_fence_button() -> Button:
	return _fence_btn


func fence_pressed() -> void:
	if station == null or not station.has_method(&"build_or_repair_fence"):
		return
	var result: Dictionary = station.call(&"build_or_repair_fence", interactor)
	_set_status(String(result.get("message", "")))
	_refresh_runtime()
	refresh_rows()


func night_watch_pressed() -> void:
	if station == null or not station.has_method(&"toggle_night_watch"):
		return
	var ok := bool(station.call(&"toggle_night_watch"))
	if ok:
		close()
	else:
		_set_status("Jaga Malam tidak tersedia")
		_refresh_campfire_ui()
	_refresh_ignition_dim()


func refuel_pressed() -> void:
	if station == null or not station.has_method(&"refuel"):
		return
	var ok: bool = bool(station.call(&"refuel", interactor))
	_set_status("Bahan bakar ditambah" if ok else _refuel_reason())
	_refresh_runtime()
	refresh_rows()


func flint_pressed() -> void:
	if station == null or not station.has_method(&"request_ignition"):
		return
	var reason := _flint_reason()
	if not reason.is_empty():
		_set_status(reason)
		return
	# Panel tetap terbuka: QTE berjalan di HUD layer lebih atas. Setelah api
	# menyala, `lit_changed` membangun ulang baris sehingga resep langsung aktif.
	var started: bool = bool(station.call(&"request_ignition", interactor))
	_set_status(FLINT_HINT if started else "Tidak bisa menyalakan api")
	_refresh_ignition_dim()
	_refresh_runtime()


## Bangun ulang daftar resep stasiun ini.
func rebuild() -> void:
	for child in _rows_box.get_children():
		_rows_box.remove_child(child)
		child.free()
	_rows.clear()
	if crafting == null or station == null:
		_set_status("Crafting tidak tersedia")
		_update_layout_for_content()
		return
	_title.text = _station_title()
	_refresh_state_label()
	_refresh_campfire_ui()
	_refresh_ignition_dim()
	var cold := _is_cold()
	_last_cold = cold
	for recipe in crafting.get_recipes_for(_station_type()):
		var row := ROW_SCENE_SCRIPT.new()
		row.station = station
		_rows_box.add_child(row)
		row.setup(recipe, crafting, crafting.inventory, cold)
		if cold:
			row.set_locked_reason(COLD_REASON)
		_rows.append(row)
	var active := crafting != null and crafting.is_crafting()
	_progress.visible = active
	if active:
		_progress.value = crafting.get_progress_ratio()
	_update_layout_for_content()


# --- Internal ---------------------------------------------------------------

## Sambungkan sekali per CraftingComponent supaya panel ikut progres/isi tas.
func _connect_crafting() -> void:
	if crafting == null:
		return
	if not crafting.craft_started.is_connected(_on_craft_started):
		crafting.craft_started.connect(_on_craft_started)
	if not crafting.craft_progress.is_connected(_on_craft_progress):
		crafting.craft_progress.connect(_on_craft_progress)
	if not crafting.craft_completed.is_connected(_on_craft_completed):
		crafting.craft_completed.connect(_on_craft_completed)
	if not crafting.craft_cancelled.is_connected(_on_craft_cancelled):
		crafting.craft_cancelled.connect(_on_craft_cancelled)
	var inventory := crafting.inventory
	if inventory != null and not inventory.inventory_changed.is_connected(_on_inventory_changed):
		inventory.inventory_changed.connect(_on_inventory_changed)
	_connected_crafting = crafting


func _connect_station_signals() -> void:
	if station == null:
		return
	var callback := Callable(self, &"_on_station_state_changed")
	# Hanya dengarkan lit_changed, bukan fuel_changed (fuel_changed terpancar tiap
	# frame saat api menyala; rebuild() di sini dulu menghancurkan tombol "Buat"
	# sebelum klik mouse selesai). Bar bahan bakar diperbarui di _refresh_runtime().
	if station.has_signal(&"lit_changed") and not station.is_connected(&"lit_changed", callback):
		station.connect(&"lit_changed", callback)


func refresh_rows() -> void:
	for row in _rows:
		if row != null and is_instance_valid(row):
			row.refresh()


func _on_craft_started(recipe: RecipeDefinition) -> void:
	_progress.visible = true
	_progress.value = 0.0
	_set_status("Membuat %s..." % recipe.display_name)
	refresh_rows()


func _on_craft_progress(ratio: float) -> void:
	_progress.visible = true
	_progress.value = clampf(ratio, 0.0, 1.0)


func _on_craft_completed(recipe: RecipeDefinition) -> void:
	_progress.visible = false
	_progress.value = 0.0
	_set_status("Selesai: %s x%d" % [recipe.display_name, maxi(recipe.result_count, 1)])
	refresh_rows()


func _on_craft_cancelled(recipe: RecipeDefinition, reason: String) -> void:
	_progress.visible = false
	_progress.value = 0.0
	_set_status("Batal: %s%s" % [recipe.display_name, " (" + reason + ")" if not reason.is_empty() else ""])
	refresh_rows()


func _on_inventory_changed() -> void:
	if _is_open:
		refresh_rows()


func _on_station_state_changed(_value: Variant = null) -> void:
	if not _is_open:
		return
	if not _is_cold():
		_set_status("Api menyala")
	rebuild()


func _station_type() -> int:
	if station != null and ("station_type" in station):
		return int(station.get("station_type"))
	return WORKBENCH_TYPE


func _station_title() -> String:
	match _station_type():
		WORKBENCH_TYPE:
			return "MEJA KERJA"
		CAMPFIRE_TYPE:
			return "API UNGGUN"
		_:
			return "STASIUN"


func _state_text() -> String:
	if _is_cold():
		return COLD_REASON
	if _station_type() == CAMPFIRE_TYPE:
		return "Api menyala"
	return "Siap dipakai"


func _is_cold() -> bool:
	return station != null and station.has_method(&"is_cold") and bool(station.call(&"is_cold"))


func _close_distance() -> float:
	return crafting.get_station_config().panel_close_distance if crafting != null else 160.0


func _refuel_reason() -> String:
	if station != null and station.has_method(&"get_refuel_block_reason"):
		return String(station.call(&"get_refuel_block_reason", interactor))
	return ""


func _flint_reason() -> String:
	if station == null or not station.has_method(&"needs_ignition"):
		return ""
	if not bool(station.call(&"needs_ignition")):
		return "Api sudah menyala" if not _is_cold() else "Tambah bahan bakar dulu"
	if station.has_method(&"get_ignite_block_reason"):
		return String(station.call(&"get_ignite_block_reason", interactor))
	return ""


func _refresh_campfire_ui() -> void:
	var is_fire := _station_type() == CAMPFIRE_TYPE
	if _campfire_box != null:
		_campfire_box.visible = is_fire
	_refuel.visible = is_fire
	_flint.visible = is_fire
	_fuel_bar.visible = is_fire
	_fuel_label.visible = is_fire
	if not is_fire:
		if _night_watch_btn != null:
			_night_watch_btn.visible = false
		if _fence_btn != null:
			_fence_btn.visible = false
		return
	_refuel.text = REFUEL_LABEL
	var refuel_reason := _refuel_reason()
	_refuel.disabled = not refuel_reason.is_empty()
	_refuel.tooltip_text = REFUEL_TOOLTIP if refuel_reason.is_empty() else "%s (%s)" % [REFUEL_TOOLTIP, refuel_reason]
	var flint_reason := _flint_reason()
	_flint.disabled = not flint_reason.is_empty()
	_flint.tooltip_text = flint_reason
	if _night_watch_btn != null:
		var show_watch := station != null and station.has_method(&"can_night_watch") and bool(station.call(&"can_night_watch"))
		_night_watch_btn.visible = is_fire and show_watch
		if show_watch:
			var watch_on := station.has_method(&"is_night_watch_active") and bool(station.call(&"is_night_watch_active"))
			_night_watch_btn.text = "Berhenti Jaga Malam" if watch_on else "Jaga Malam"
	_refresh_fence_button(is_fire)


func _refresh_runtime() -> void:
	if station == null or not is_instance_valid(station):
		return
	_refresh_state_label()
	if crafting != null and crafting.is_crafting():
		_progress.visible = true
		_progress.value = crafting.get_progress_ratio()
	var cold := _is_cold()
	if cold != _last_cold:
		_last_cold = cold
		rebuild()
		return
	var max_fuel := 1.0
	if station.has_method(&"get_max_fuel"):
		max_fuel = maxf(float(station.call(&"get_max_fuel")), 1.0)
	_fuel_bar.max_value = max_fuel
	if station.has_method(&"get_fuel"):
		_fuel_bar.value = clampf(float(station.call(&"get_fuel")), 0.0, max_fuel)
		_fuel_label.text = FUEL_TEXT % [int(_fuel_bar.value), int(max_fuel)]
	_refresh_campfire_ui()
	_refresh_ignition_dim()


func _find_player() -> Node2D:
	var tree := get_tree()
	if tree == null:
		return null
	return tree.get_first_node_in_group(PLAYER_GROUP) as Node2D


func _find_crafting() -> CraftingComponent:
	var p := _find_player()
	if p == null:
		return null
	return p.get_node_or_null(CRAFTING_NAME) as CraftingComponent


func _ensure_scene_ui() -> void:
	if get_node_or_null("Root") != null:
		return
	var packed := load(STATION_PANEL_SCENE_PATH) as PackedScene
	if packed == null:
		return
	var inst := packed.instantiate()
	var scene_root := inst.get_node_or_null("Root")
	if scene_root != null:
		inst.remove_child(scene_root)
		_clear_owner_recursive(scene_root)
		add_child(scene_root)
	inst.free()


func _clear_owner_recursive(node: Node) -> void:
	node.owner = null
	for child in node.get_children():
		_clear_owner_recursive(child)


func _bind_ui() -> void:
	_root = get_node_or_null("Root") as Control
	if _root == null:
		return
	_dim = _root.get_node_or_null("Dim") as ColorRect
	_frame = _root.get_node_or_null("Center/Frame") as PanelContainer
	var vbox := _root.get_node_or_null("Center/Frame/Margin/VBox")
	if vbox != null:
		_title = vbox.get_node_or_null("Header/TitleBox/Title") as Label
		_state = vbox.get_node_or_null("Header/TitleBox/State") as Label
		_close_btn = vbox.get_node_or_null("Header/CloseBtn") as Button
		_campfire_box = vbox.get_node_or_null("CampfireBox") as PanelContainer
		_fuel_label = vbox.get_node_or_null("CampfireBox/CampfireVBox/FuelHeader/FuelLabel") as Label
		_fuel_bar = vbox.get_node_or_null("CampfireBox/CampfireVBox/FuelBar") as ProgressBar
		_refuel = vbox.get_node_or_null("CampfireBox/CampfireVBox/FireRow/RefuelBtn") as Button
		_flint = vbox.get_node_or_null("CampfireBox/CampfireVBox/FireRow/FlintBtn") as Button
		_night_watch_btn = vbox.get_node_or_null("CampfireBox/CampfireVBox/FireRow/NightWatchBtn") as Button
		_fence_btn = vbox.get_node_or_null("CampfireBox/CampfireVBox/FireRow/FenceBtn") as Button
		_progress = vbox.get_node_or_null("CraftProgress") as ProgressBar
		_status = vbox.get_node_or_null("StatusLabel") as Label
		_recipes_scroll = vbox.get_node_or_null("RecipesBox/RecipesScroll") as ScrollContainer
		_rows_box = vbox.get_node_or_null("RecipesBox/RecipesScroll/Rows") as VBoxContainer
		_empty_label = vbox.get_node_or_null("RecipesBox/EmptyLabel") as Label

	if _close_btn != null and not _close_btn.pressed.is_connected(close):
		_close_btn.pressed.connect(close)
	if _refuel != null and not _refuel.pressed.is_connected(refuel_pressed):
		_refuel.pressed.connect(refuel_pressed)
	if _flint != null and not _flint.pressed.is_connected(flint_pressed):
		_flint.pressed.connect(flint_pressed)
	if _night_watch_btn != null and not _night_watch_btn.pressed.is_connected(night_watch_pressed):
		_night_watch_btn.pressed.connect(night_watch_pressed)
	if _fence_btn != null and not _fence_btn.pressed.is_connected(fence_pressed):
		_fence_btn.pressed.connect(fence_pressed)


func _refresh_fence_button(is_fire: bool) -> void:
	if _fence_btn == null:
		return
	var has_ring := is_fire and station != null and station.has_method(&"has_fence_ring") and bool(station.call(&"has_fence_ring"))
	_fence_btn.visible = has_ring
	if not has_ring:
		return
	var info: Dictionary = station.call(&"get_fence_status")
	var built := int(info.get("built", 0))
	var total := int(info.get("total", 0))
	var damaged := int(info.get("damaged", 0))
	var next_slot: Variant = info.get("next_slot", null)
	if next_slot != null:
		_fence_btn.text = "Pagar (%d/%d)" % [built, total]
		_fence_btn.tooltip_text = "Pasang pagar kayu (1 Kayu, 1 Serat)"
	elif damaged > 0:
		_fence_btn.text = "Perbaiki Pagar"
		_fence_btn.tooltip_text = "Perbaiki pagar kayu (1 Kayu)"
	else:
		_fence_btn.text = "Pagar (%d/%d)" % [built, total]
		_fence_btn.tooltip_text = "Semua pagar sudah utuh"
	var reason := String(station.call(&"get_fence_block_reason", interactor))
	_fence_btn.disabled = not reason.is_empty()
	if not reason.is_empty():
		_fence_btn.tooltip_text = "%s (%s)" % [_fence_btn.tooltip_text, reason]


func _set_status(text: String) -> void:
	if _status == null:
		return
	_status.text = text
	_status.visible = not text.is_empty()


func _refresh_state_label() -> void:
	if _state == null:
		return
	_state.text = _state_text()
	_state.add_theme_color_override("font_color", STATE_COLOR_COLD if _is_cold() else STATE_COLOR_READY)


func _refresh_ignition_dim() -> void:
	var active := _is_open and _ignition_active()
	if _dim != null:
		_dim.color = DIM_COLOR_IGNITION if active else DIM_COLOR_NORMAL
	if _frame != null:
		_frame.modulate = FRAME_MODULATE_IGNITION if active else FRAME_MODULATE_NORMAL


func _update_layout_for_content() -> void:
	var count := _rows.size()
	var is_empty := count == 0
	if _empty_label != null:
		_empty_label.visible = is_empty
	if _recipes_scroll != null:
		_recipes_scroll.visible = not is_empty
		if not is_empty:
			var max_h := MAX_SCROLL_HEIGHT_CAMPFIRE if (_campfire_box != null and _campfire_box.visible) else MAX_SCROLL_HEIGHT_WORKBENCH
			var needed_h := float(count) * ROW_ESTIMATED_HEIGHT + float(maxi(count - 1, 0)) * ROW_SEPARATION + 4.0
			_recipes_scroll.custom_minimum_size.y = minf(needed_h, max_h)
	if _frame != null:
		_frame.size = Vector2.ZERO
