extends CanvasLayer

## Mission 9 polish / Fase 2A: penunjuk arah base saat pemain jauh dari camp.
## Hanya membaca posisi; tidak mengubah state gameplay.
## Label di-anchor ke pojok kanan-atas viewport, bukan piksel tetap.
##
## Fase 2A: pusat base dibaca dari `CampAnchor.get_center()`. Sebelumnya node
## `CampAnchor` di-cast ke `Node2D` (padahal ia `Node` bertipe `class_name`
## CampAnchor), jadi panah tidak pernah muncul. Jarak tampil kini dari
## `compass_config.tres`.

const PLAYER_GROUP := &"player"
const CONFIG_PATH := "res://src/data/configs/compass_config.tres"
const SCENE_PATH := "res://src/ui/hud/compass/camp_arrow.tscn"
const FORMAT := "%s Base %d px"
const EDGE_MARGIN := 44.0

@export var config: CompassConfig

var _panel: Control
var _badge: Control
var _distance_label: Label
var _label: Label
var _player: Node2D
var _anchor: Node


func _ready() -> void:
	layer = 13
	process_mode = Node.PROCESS_MODE_ALWAYS
	if config == null:
		config = load(CONFIG_PATH) as CompassConfig
	_build()
	refresh()


func _process(_delta: float) -> void:
	refresh()


## Dipakai tes dan _process: hitung ulang teks/visibilitas.
func refresh() -> void:
	if _label == null:
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(PLAYER_GROUP) as Node2D
	if _anchor == null or not is_instance_valid(_anchor):
		_anchor = find_anchor()
	var center := get_anchor_center()
	if _player == null or _anchor == null or not _is_anchor_ready():
		_set_visible(false)
		return
	var to_anchor := center - _player.global_position
	var distance := to_anchor.length()
	var should_show := distance > get_show_distance()
	_set_visible(should_show)
	if not should_show:
		return
	_update_edge_position(to_anchor)
	if _distance_label != null:
		_distance_label.text = "%dm" % maxi(1, int(round(distance / 32.0)))
	if _label != null:
		_label.text = FORMAT % [Dir4.glyph(to_anchor), int(round(distance))]


## Dipakai tes: teks penunjuk saat ini (kosong bila disembunyikan).
func get_text() -> String:
	if not is_showing() or _label == null:
		return ""
	return _label.text


func get_label() -> Label:
	return _label


func is_showing() -> bool:
	return _panel != null and _panel.visible


func get_show_distance() -> float:
	return 340.0 if config == null else config.camp_arrow_distance


## Panah hanya berguna setelah base ditentukan (sebelum itu BaseHUD yang
## memandu menekan B).
func _is_anchor_ready() -> bool:
	if _anchor == null:
		return false
	if _anchor.has_method(&"is_founded"):
		return bool(_anchor.call(&"is_founded"))
	return true


func get_anchor_center() -> Vector2:
	if _anchor == null:
		return Vector2.ZERO
	if _anchor.has_method(&"get_center"):
		var center: Vector2 = _anchor.call(&"get_center")
		return center
	var node2d := _anchor as Node2D
	return node2d.global_position if node2d != null else Vector2.ZERO


func find_anchor() -> Node:
	var tree := get_tree()
	if tree == null:
		return null
	var found := tree.get_first_node_in_group(CampAnchor.GROUP)
	if found != null:
		return found
	var scene := tree.current_scene
	if scene == null:
		return null
	return scene.find_child("CampAnchor", true, false)


func _update_edge_position(to_anchor: Vector2) -> void:
	if _panel == null:
		return
	var vp := get_viewport()
	var vp_size := vp.get_visible_rect().size if vp != null else Vector2(1280.0, 720.0)
	if vp_size.x <= 0.0 or vp_size.y <= 0.0:
		vp_size = Vector2(1280.0, 720.0)
	var half := vp_size * 0.5
	var dir := to_anchor.normalized()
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
	_badge = get_node_or_null("Root/Panel/Badge") as Control
	_distance_label = get_node_or_null("Root/Panel/DistanceLabel") as Label
	_label = get_node_or_null("Root/Label") as Label
	_set_visible(false)


func _clear_owner_recursive(node: Node) -> void:
	node.owner = null
	for child in node.get_children():
		_clear_owner_recursive(child)


func _glyph(direction: Vector2) -> String:
	return Dir4.glyph(direction)
