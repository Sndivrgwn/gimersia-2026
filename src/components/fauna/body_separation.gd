class_name BodySeparation
extends RefCounted

## Mission 10 Phase 4: pemisah badan terakhir. Bila dua badan bertumpuk lebih
## dari `max_overlap_px`, badan yang memanggil bergeser menjauh paling banyak
## `separation_speed * delta` per tick. Tidak pernah menembus dinding/pagar
## (move_and_collide memakai mask badan), tidak pernah masuk zona sungai, dan
## tidak pernah bergerak mendekati pemain.

const FAUNA_GROUP := &"fauna"
const PLAYER_GROUP := &"player"
const DEFAULT_MAX_OVERLAP := 2.0
const DEFAULT_SEPARATION_SPEED := 60.0
const RADIUS_META := &"_cached_body_radius"
const GRID_CELL_SIZE := 96.0

static var _grid_frame: int = -1
static var _grid_tree_id: int = 0
static var _grid_count: int = 0
static var _grid: Dictionary = {}
## Fase 1: buffer kandidat dipakai ulang supaya apply() tidak mengalokasi Array
## baru untuk setiap fauna setiap physics tick. Aman karena array hanya dibaca
## sampai loop apply() selesai dan tidak ada pemanggilan bersarang.
static var _scratch: Array[Node] = []


## Geser `body` menjauh dari badan lain yang terlalu bertumpuk. Mengembalikan
## total perpindahan yang benar-benar dicoba (untuk tes).
static func apply(body: CharacterBody2D, delta: float, player: Node = null) -> Vector2:
	if body == null or not is_instance_valid(body) or delta <= 0.0:
		return Vector2.ZERO
	var tree := body.get_tree()
	if tree == null:
		return Vector2.ZERO
	var profile := BodyProfileApplier.profile_of(body)
	var max_overlap := profile.max_overlap_px if profile != null else DEFAULT_MAX_OVERLAP
	var speed := profile.separation_speed if profile != null else DEFAULT_SEPARATION_SPEED
	if speed <= 0.0:
		return Vector2.ZERO
	var radius := radius_of(body)
	var player_position := _position_of(player)
	var player_radius := radius_of(player) if player_position != Vector2.INF else 12.0
	var body_pos := body.global_position
	var moved := Vector2.ZERO
	for other in _candidates_for(body, tree, body_pos):
		if other == body or not is_instance_valid(other):
			continue
		var other_radius := radius_of(other)
		var other_position := (other as Node2D).global_position
		var dx := body_pos.x - other_position.x
		var dy := body_pos.y - other_position.y
		var max_d := radius + other_radius - max_overlap
		if max_d <= 0.0 or absf(dx) >= max_d or absf(dy) >= max_d:
			continue
		var dist_sq := dx * dx + dy * dy
		if dist_sq >= max_d * max_d:
			continue
		var offset := Vector2(dx, dy)
		var distance := sqrt(dist_sq)
		if distance <= 0.0001:
			offset = Vector2.RIGHT
			distance = 0.0001
		var overlap := radius + other_radius - distance
		var direction := offset / distance
		var step := minf(overlap - max_overlap, speed * delta)
		# Jangan mendorong badan ke dalam pemain: hanya relevan bila pemain sudah
		# dekat; badan yang jauh tetap boleh berpisah walau pemain searah.
		if player_position != Vector2.INF:
			var to_player := player_position - body_pos
			var near_player := radius + player_radius + max_overlap + step
			var player_dist_sq := to_player.length_squared()
			if player_dist_sq <= near_player * near_player and player_dist_sq > 0.00000001:
				var player_distance := sqrt(player_dist_sq)
				if direction.dot(to_player / player_distance) > 0.001:
					continue
		if step <= 0.0:
			continue
		var motion := direction * step
		if _is_river(body_pos + motion):
			continue
		if _blocked_by_world(body, direction, step, radius):
			continue
		# Depenetrasi harus bisa melepas badan yang SUDAH bertumpuk, jadi tidak
		# lewat move_and_collide (yang berhenti saat sudah bersentuhan). Dinding,
		# pagar, dan sungai sudah diperiksa di atas.
		body_pos += motion
		body.global_position = body_pos
		moved += motion
	return moved


## Radius badan dari CircleShape2D pertama; default 12 px.
static func radius_of(body: Node) -> float:
	if body == null or not is_instance_valid(body):
		return 12.0
	if body.has_meta(RADIUS_META):
		return float(body.get_meta(RADIUS_META))
	var node := body as Node2D
	if node == null:
		return 12.0
	var radius := 12.0
	for child in node.get_children():
		var shape_node := child as CollisionShape2D
		if shape_node == null:
			continue
		var circle := shape_node.shape as CircleShape2D
		if circle != null:
			radius = circle.radius
			break
	body.set_meta(RADIUS_META, radius)
	return radius


static func _candidates_for(body: CharacterBody2D, tree: SceneTree, body_pos: Vector2) -> Array[Node]:
	if Engine.is_in_physics_frame() and body.is_in_group(FAUNA_GROUP):
		_ensure_grid(tree)
		if _grid_count > 8:
			_scratch.clear()
			var cx := floori(body_pos.x / GRID_CELL_SIZE)
			var cy := floori(body_pos.y / GRID_CELL_SIZE)
			for oy in range(-1, 2):
				for ox in range(-1, 2):
					var cell := Vector2i(cx + ox, cy + oy)
					if not _grid.has(cell):
						continue
					var bucket: Array = _grid[cell]
					for node in bucket:
						if node != body:
							_scratch.append(node)
			return _scratch
	return _nearby_bodies(body, tree)


static func _ensure_grid(tree: SceneTree) -> void:
	var frame := Engine.get_physics_frames()
	var tree_id := tree.get_instance_id()
	if _grid_frame == frame and _grid_tree_id == tree_id:
		return
	_grid_frame = frame
	_grid_tree_id = tree_id
	_grid.clear()
	_grid_count = 0
	for node in tree.get_nodes_in_group(FAUNA_GROUP):
		if not (node is CharacterBody2D) or not is_instance_valid(node):
			continue
		if node is Player or node.is_in_group(PLAYER_GROUP):
			continue
		var pos := (node as Node2D).global_position
		var cell := Vector2i(floori(pos.x / GRID_CELL_SIZE), floori(pos.y / GRID_CELL_SIZE))
		if not _grid.has(cell):
			_grid[cell] = []
		(_grid[cell] as Array).append(node)
		_grid_count += 1


static func _nearby_bodies(body: CharacterBody2D, tree: SceneTree = null) -> Array[Node]:
	var result: Array[Node] = []
	if tree == null:
		tree = body.get_tree()
	if tree == null:
		return result
	var seen: Dictionary = {body: true}
	for node in tree.get_nodes_in_group(FAUNA_GROUP):
		if seen.has(node) or not (node is CharacterBody2D):
			continue
		if node is Player or node.is_in_group(PLAYER_GROUP):
			continue
		seen[node] = true
		result.append(node)
	# Badan tanpa grup (tes/stub) tetap dihitung bila bersaudara, kecuali Player.
	var parent := body.get_parent()
	if parent != null:
		for child in parent.get_children():
			if seen.has(child) or not (child is CharacterBody2D):
				continue
			if child is Player or child.is_in_group(PLAYER_GROUP):
				continue
			seen[child] = true
			result.append(child)
	return result


static func _position_of(node: Node) -> Vector2:
	if node is Node2D and is_instance_valid(node):
		return (node as Node2D).global_position
	return Vector2.INF


static func _is_river(position: Vector2) -> bool:
	return IslandZones.zone_at(position) == IslandZones.Zone.RIVER


## Ray singkat ke arah gerak, diperpanjang radius badan, hanya terhadap dunia
## dan pagar. Mencegah depenetrasi menembus dinding/pagar.
static func _blocked_by_world(body: CharacterBody2D, direction: Vector2, step: float, radius: float = -1.0) -> bool:
	var world := body.get_world_2d()
	if world == null:
		return false
	var space := world.direct_space_state
	if space == null:
		return false
	if radius < 0.0:
		radius = radius_of(body)
	var from := body.global_position
	var to := from + direction * (step + radius)
	var query := PhysicsRayQueryParameters2D.create(
		from, to, PhysicsLayers.WORLD | PhysicsLayers.FENCE_LAYER, [body.get_rid()]
	)
	return not space.intersect_ray(query).is_empty()
