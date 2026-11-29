extends GutTest

const PLAYER_SCENE: PackedScene = preload("res://src/entities/player/player.tscn")
const RESOURCE_SCENE: PackedScene = preload("res://src/entities/props/resource_node/resource_node.tscn")
const TWIG_DEF: ResourceNodeDefinition = preload("res://src/data/gathering/twig.tres")
const DAY_NIGHT_DEFAULT: DayNightConfig = preload("res://src/data/configs/environment/day_night_default.tres")
const DEER_PROFILE: BodyProfile = preload("res://src/data/configs/physics/body_island_deer.tres")

class Target extends Node2D:
	var health: HealthComponent

	func _init() -> void:
		health = HealthComponent.new()
		health.name = "HealthComponent"
		add_child(health)
		health.setup(80.0)

	func can_be_auto_targeted() -> bool:
		return true


class StubClock extends Node:
	signal day_started(day: int)
	signal rescue_started

	func is_night() -> bool:
		return false

	func get_time_scale() -> float:
		return 1.0

	func get_current_day() -> int:
		return 1

	func get_max_days() -> int:
		return 7


func after_each() -> void:
	for node in get_tree().get_nodes_in_group(&"loot_bag"):
		node.free()


func test_player_z_index_is_in_front_of_resource_node() -> void:
	var player := PLAYER_SCENE.instantiate() as Player
	var res := RESOURCE_SCENE.instantiate() as ResourceNode
	res.definition = TWIG_DEF
	add_child_autofree(player)
	add_child_autofree(res)
	assert_gt(player.z_index, res.z_index, "Player harus berada di depan ResourceNode")


func test_day_night_default_cycle_is_five_minutes() -> void:
	assert_almost_eq(DAY_NIGHT_DEFAULT.cycle_duration, 300.0, 0.001, "Satu siklus hari+malam harus 300 detik (5 menit)")
	var fresh := DayNightConfig.new()
	assert_almost_eq(fresh.cycle_duration, 300.0, 0.001)


func test_player_visual_plays_attack_on_manual_and_auto_hit() -> void:
	var player := PLAYER_SCENE.instantiate() as Player
	add_child_autofree(player)
	var inv := InventoryComponent.new()
	inv.name = "InventoryComponent"
	player.add_child(inv)
	var combat := CombatComponent.new()
	combat.name = "CombatComponent"
	combat.ignore_ui_guard = true
	player.add_child(combat)
	combat.setup(player)

	var slot := player.get_node_or_null("VisualSlot") as VisualSlot
	var driver := slot.get_node_or_null("Driver") as PlayerVisual
	assert_not_null(slot)
	assert_not_null(driver)
	driver.bind()

	# Manual swing -> state attack dengan arah aim, bertahan >= 0.35s
	combat.swing_manual(Vector2.RIGHT)
	assert_eq(slot.get_state(), &"attack")
	assert_eq(slot.get_direction(), &"right")
	driver.step(0.25)
	assert_eq(slot.get_state(), &"attack", "Animasi attack belum selesai sebelum 0.35s")
	driver.step(0.2)
	assert_eq(slot.get_state(), &"idle")

	# Auto-attack hit_dealt -> juga memicu animasi attack ke arah target
	var target := Target.new()
	add_child_autofree(target)
	target.global_position = Vector2(0.0, -30.0)
	combat.tick(1.0)
	assert_eq(slot.get_state(), &"attack")
	assert_eq(slot.get_direction(), &"up")


func test_player_visual_plays_hurt_and_spawns_death_corpse() -> void:
	var host := Node2D.new()
	add_child_autofree(host)
	var player := PLAYER_SCENE.instantiate() as Player
	host.add_child(player)
	var inv := InventoryComponent.new()
	inv.name = "InventoryComponent"
	player.add_child(inv)
	var receiver := PlayerDamageReceiver.new()
	receiver.name = "PlayerDamageReceiver"
	player.add_child(receiver)
	receiver.setup(player)
	var clock := StubClock.new()
	host.add_child(clock)
	var needs := player.get_node("NeedsComponent") as NeedsComponent
	needs.clock = clock
	var death := DeathController.new()
	death.name = "DeathController"
	host.add_child(death)
	death.setup(player)

	var slot := player.get_node_or_null("VisualSlot") as VisualSlot
	var driver := slot.get_node_or_null("Driver") as PlayerVisual
	driver.bind()

	# Hurt
	receiver.receive_hit(10.0, null)
	assert_eq(slot.get_state(), &"hurt")
	driver.step(0.30)
	assert_eq(slot.get_state(), &"hurt", "Animasi hurt bertahan >= 0.45s")
	driver.step(0.25)
	assert_eq(slot.get_state(), &"idle")

	# Death -> langsung state death + corpse PROCESS_MODE_ALWAYS
	player.stats.set_hp(0.0)
	assert_eq(slot.get_state(), &"death")
	var corpse := host.get_node_or_null("PlayerDeathCorpse") as Node2D
	if slot.is_showing_art():
		assert_not_null(corpse, "Jasad animasi death harus dibuat saat pemain tewas")
		assert_eq(corpse.process_mode, Node.PROCESS_MODE_ALWAYS)

	# Respawn -> corpse dibersihkan dan driver kembali hidup
	assert_true(death.respawn())
	assert_false(driver.is_dead())
	await wait_process_frames(2)
	assert_null(host.get_node_or_null("PlayerDeathCorpse"))


func test_body_separation_handles_many_fauna_correctly() -> void:
	var bodies: Array[CharacterBody2D] = []
	for i in 60:
		var body := CharacterBody2D.new()
		body.add_to_group(&"fauna")
		var shape := CollisionShape2D.new()
		var circle := CircleShape2D.new()
		circle.radius = 12.0
		shape.shape = circle
		body.add_child(shape)
		add_child_autofree(body)
		body.global_position = Vector2(float(i / 2) * 80.0, float(i % 2) * 8.0)
		BodyProfileApplier.apply(body, DEER_PROFILE, true)
		bodies.append(body)

	var before := bodies[0].global_position.distance_to(bodies[1].global_position)
	var moved := BodySeparation.apply(bodies[0], 0.5)
	assert_gt(moved.length(), 0.0, "BodySeparation tetap memisahkan badan yang bertumpuk")
	assert_gt(bodies[0].global_position.distance_to(bodies[1].global_position), before)


func test_resource_node_disables_idle_processing_and_syncs_state() -> void:
	var res := RESOURCE_SCENE.instantiate() as ResourceNode
	res.definition = TWIG_DEF
	add_child_autofree(res)
	var slot := res.get_node_or_null("VisualSlot") as VisualSlot
	var driver := slot.get_node_or_null("Driver") as ResourceVisual
	assert_not_null(slot)
	assert_not_null(driver)
	assert_false(slot.is_processing(), "VisualSlot ResourceNode harus nonaktif saat idle")
	assert_false(driver.is_processing(), "ResourceVisual harus nonaktif saat idle")
	assert_eq(slot.get_state(), &"full")

	res._set_depleted(true)
	assert_eq(slot.get_state(), &"depleted")
	res._set_depleted(false)
	assert_eq(slot.get_state(), &"full")


func test_player_visual_switches_to_swim_when_wading() -> void:
	var player := PLAYER_SCENE.instantiate() as Player
	add_child_autofree(player)
	var slot := player.get_node_or_null("VisualSlot") as VisualSlot
	var driver := slot.get_node_or_null("Driver") as PlayerVisual
	assert_not_null(slot)
	assert_not_null(driver)

	player.set_wading(true)
	driver.step(0.016)
	assert_eq(slot.get_state(), &"swim", "Saat di air harus memakai animasi swim")

	player.set_wading(false)
	driver.step(0.016)
	assert_eq(slot.get_state(), &"idle", "Keluar dari air kembali ke idle")

	var frames := load("res://assets/characters/player/player.tres") as SpriteFrames
	assert_not_null(frames)
	for anim in ["swim_down", "swim_left", "swim_right", "swim_up"]:
		assert_true(frames.has_animation(anim), "player.tres harus punya animasi %s" % anim)
		assert_gt(frames.get_frame_count(anim), 0, "%s tidak boleh kosong" % anim)
