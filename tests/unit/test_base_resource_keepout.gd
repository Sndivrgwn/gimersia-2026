extends GutTest

## Base yang sudah ditetapkan harus bersih dari resource gatherable.

const RESOURCE_SCENE: PackedScene = preload("res://src/entities/props/resource_node/resource_node.tscn")
const CENTER := Vector2(1000.0, 500.0)

var _anchor: CampAnchor


func before_each() -> void:
	_anchor = CampAnchor.new()
	add_child_autofree(_anchor)


func _spawn(position: Vector2) -> ResourceNode:
	var node := RESOURCE_SCENE.instantiate() as ResourceNode
	node.position = position
	add_child(node)
	return node


func test_founding_base_removes_resources_inside_ring_only() -> void:
	var inside := _spawn(CENTER + Vector2(150.0, 0.0))
	var outside := _spawn(CENTER + Vector2(250.0, 0.0))

	assert_true(_anchor.found(CENTER), "base valid didirikan")
	await get_tree().process_frame

	assert_false(is_instance_valid(inside), "resource di dalam ring base dibuang")
	assert_true(is_instance_valid(outside), "resource di luar ring tetap ada")
	outside.free()


func test_resource_spawned_after_base_founded_is_removed() -> void:
	assert_true(_anchor.found(CENTER), "base valid didirikan")
	var inside := _spawn(CENTER)
	await get_tree().process_frame
	assert_false(is_instance_valid(inside), "resource baru di area base langsung dibuang")
