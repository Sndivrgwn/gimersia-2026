class_name TargetIndicator
extends Node2D

## Fase 2C: penanda target auto-attack.
##
## Node2D kosmetik di dunia: mengikuti `CombatComponent.get_auto_target()` dan
## menggambar chevron kecil di atas hewan yang akan dipukul otomatis. Tidak
## membaca input dan tidak mengubah state gameplay; kalau tidak ada target,
## penanda disembunyikan.

const COMBAT_NAME := "CombatComponent"
const MARKER_COLOR := Color("#E58A73")
const MARKER_HIGHLIGHT := Color("#FFFDF9")
const MARKER_OUTLINE := Color("#3E271A")
const OFFSET_Y := 36.0
const BOB_SPEED := 6.0
const BOB_AMP := 2.5

@export var combat: CombatComponent

var _marker: Polygon2D
var _highlight: Polygon2D
var _outline: Line2D
var _target: Node
var _bob_time: float = 0.0


func _ready() -> void:
	_build()
	tick(0.0)


func _process(delta: float) -> void:
	tick(delta)


func tick(delta: float = 0.0) -> void:
	_bind()
	var target: Node = combat.get_auto_target() if combat != null else null
	_target = target
	var body := target as Node2D
	if body == null:
		visible = false
		_bob_time = 0.0
		return
	_bob_time += maxf(delta, 0.0)
	var bob_y := sin(_bob_time * BOB_SPEED) * BOB_AMP
	global_position = body.global_position + Vector2(0.0, -OFFSET_Y + bob_y)
	visible = true


## Target yang sedang ditandai (dipakai tes).
func get_target() -> Node:
	return _target if _target != null and is_instance_valid(_target) else null


func is_showing() -> bool:
	return visible and get_target() != null


func _bind() -> void:
	if combat == null or not is_instance_valid(combat):
		var parent := get_parent()
		combat = parent.get_node_or_null(COMBAT_NAME) as CombatComponent if parent != null else null


func _build() -> void:
	top_level = true
	z_index = 6
	visible = false
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var points := PackedVector2Array([
		Vector2(-7.0, -11.0), Vector2(0.0, -12.5), Vector2(7.0, -11.0), Vector2(0.0, 0.0)
	])
	_marker = Polygon2D.new()
	_marker.name = "Marker"
	_marker.color = MARKER_COLOR
	_marker.antialiased = true
	_marker.polygon = points
	add_child(_marker)

	_highlight = Polygon2D.new()
	_highlight.name = "Highlight"
	_highlight.color = Color(MARKER_HIGHLIGHT.r, MARKER_HIGHLIGHT.g, MARKER_HIGHLIGHT.b, 0.45)
	_highlight.antialiased = true
	_highlight.polygon = PackedVector2Array([
		Vector2(-4.0, -9.5), Vector2(0.0, -10.5), Vector2(4.0, -9.5), Vector2(0.0, -5.5)
	])
	add_child(_highlight)

	_outline = Line2D.new()
	_outline.name = "Outline"
	_outline.closed = true
	_outline.width = 2.2
	_outline.default_color = MARKER_OUTLINE
	_outline.joint_mode = Line2D.LINE_JOINT_ROUND
	_outline.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_outline.end_cap_mode = Line2D.LINE_CAP_ROUND
	_outline.antialiased = true
	_outline.points = points
	add_child(_outline)


func _scaled(points: PackedVector2Array, factor: float) -> PackedVector2Array:
	var result := PackedVector2Array()
	for point in points:
		result.append(point * factor)
	return result
