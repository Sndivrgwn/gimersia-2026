extends CanvasLayer

## Fase 2B: penanda arah ke tas jatuh (LootBag) setelah pemain mati.
##
## Read-only. Tas dibaca dari grup `loot_bag` (LootBag mendaftar sendiri dan
## bebas saat kosong), jadi penanda hilang otomatis begitu tas diambil. Pola
## sama dengan panah base: glyph arah + jarak, di pojok kanan-atas di bawah
## panah base.

const PLAYER_GROUP := &"player"
const LOOT_GROUP := &"loot_bag"
const CONFIG_PATH := "res://src/data/configs/compass_config.tres"
const SCENE_PATH := "res://src/ui/hud/compass/loot_arrow.tscn"
const FORMAT := "%s Tas %d px"
const EDGE_MARGIN := 44.0

@export var config: CompassConfig

var _panel: Control
var _distance_label: Label
var _label: Label
var _player: Node2D


func _ready() -> void:
	layer = 13
	process_mode = Node.PROCESS_MODE_ALWAYS
	if config == null:
		config = load(CONFIG_PATH) as CompassConfig
	_build()
	refresh()


func _process(_delta: float) -> void:
	refresh()


## Dipakai tes dan _process: cari tas terdekat, perbarui teks/visibilitas.
func refresh() -> void:
	if _label == null:
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(PLAYER_GROUP) as Node2D
	var bag := find_nearest_bag()
	if _player == null or bag == null:
		_set_visible(false)
		return
	var to_bag := bag.global_position - _player.global_position
	var distance := to_bag.length()
	var should_show := distance > get_hide_distance()
	_set_visible(should_show)
	if not should_show:
		return
	_update_edge_position(to_bag)
	if _distance_label != null:
		_distance_label.text = "%dm" % maxi(1, int(round(distance / 32.0)))
	if _label != null:
		_label.text = FORMAT % [_glyph(to_bag), int(round(distance))]


func get_text() -> String:
	if not is_showing() or _label == null:
		return ""
	return _label.text


func get_label() -> Label:
	return _label


func is_showing() -> bool:
	return _panel != null and _panel.visible


func get_hide_distance() -> float:
	return 40.0 if config == null else config.loot_arrow_distance


## Tas terdekat yang masih ada; null bila tidak ada tas di dunia.
func find_nearest_bag() -> Node2D:
	var tree := get_tree()
	if tree == null:
		return null
	var best: Node2D = null
	var best_distance := INF
	for node in tree.get_nodes_in_group(LOOT_GROUP):
		var bag := node as Node2D
		if bag == null or not is_instance_valid(bag) or bag.is_queued_for_deletion():
			continue
		var distance := 0.0
		if _player != null and is_instance_valid(_player):
			distance = _player.global_position.distance_to(bag.global_position)
		if distance < best_distance:
			best = bag
			best_distance = distance
	return best


func _update_edge_position(to_bag: Vector2) -> void:
	if _panel == null:
		return
	var vp := get_viewport()
	var vp_size := vp.get_visible_rect().size if vp != null else Vector2(1280.0, 720.0)
	if vp_size.x <= 0.0 or vp_size.y <= 0.0:
		vp_size = Vector2(1280.0, 720.0)
	var half := vp_size * 0.5
	var dir := to_bag.normalized()
	if dir == Vector2.ZERO:
		dir = Vector2.RIGHT
	var max_x := maxf(half.x - EDGE_MARGIN, 1.0)
	var max_y := maxf(half.y - EDGE_MARGIN, 1.0)
	var tx := max_x / absf(dir.x) if absf(dir.x) > 0.0001 else INF
	var ty := max_y / absf(dir.y) if absf(dir.y) > 0.0001 else INF
	var t := minf(tx, ty)
	var center_pos := half + dir * t
	_panel.position = center_pos - (_panel.size * 0.5)


func _set_visible(shown: bool) -> void:
	if _panel != null:
		_panel.visible = shown


func _build() -> void:
	if get_node_or_null("Root") == null:
		var packed := load(SCENE_PATH) as PackedScene
		if packed != null:
			var instance := packed.instantiate()
			var root := instance.get_node_or_null("Root")
			if root != null:
				instance.remove_child(root)
				_clear_owner_recursive(root)
				add_child(root)
			instance.free()
	_panel = get_node_or_null("Root/Panel") as Control
	_distance_label = get_node_or_null("Root/Panel/DistanceLabel") as Label
	_label = get_node_or_null("Root/Label") as Label
	_set_visible(false)


func _clear_owner_recursive(node: Node) -> void:
	node.owner = null
	for child in node.get_children():
		_clear_owner_recursive(child)


func _glyph(direction: Vector2) -> String:
	if direction == Vector2.ZERO:
		return "↑"
	var angle := direction.angle()
	if angle >= -PI / 4.0 and angle < PI / 4.0:
		return "→"
	if angle >= PI / 4.0 and angle < 3.0 * PI / 4.0:
		return "↓"
	if angle >= -3.0 * PI / 4.0 and angle < -PI / 4.0:
		return "↑"
	return "←"
