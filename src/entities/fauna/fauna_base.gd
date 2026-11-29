class_name FaunaBase
extends CharacterBody2D

## Basis fauna: HP, temperament, modifier kecepatan/kecepatan serang,
## scaling malam, Dazzled, gerak mengembara, kabur, dan jatuhan item.
##
## Mission 9: fauna dengan `config.blocks_player` true (babi) berada di layer
## FAUNA_BODY sehingga pemain tidak bisa menembusnya; fauna lain tetap layer 0
## (bisa ditembus). Mask fauna: dinding pantai + pagar + FAUNA_BODY (fauna tidak
## saling menumpuk) + PLAYER_BODY bila memblokir pemain.
## Komponen ini tidak memakai physics query untuk menyerang; itu tugas subclass.

signal died(node: Node)

enum Temperament { PASSIVE, NEUTRAL, HOSTILE }

const GROUP := &"fauna"
const STRUCTURE_GROUP := &"camp_structure"
const PLAYER_GROUP := &"player"
const DAMAGE_RECEIVER_NAME := "PlayerDamageReceiver"
const PICKUP_SCENE_PATH := "res://src/entities/props/item_pickup.tscn"
const DAZZLE_SOURCE := &"dazzle"
const DAZZLE_SPEED := 0.7
const DAZZLE_ATTACK := 0.75
## Fase 3: zoom kamera 3.0 (malam 2.75) membuat area terlihat hanya ~384x216 px
## (radius sudut ~220 px). Radius tick penuh 900 px berarti fauna jauh di luar
## layar tetap tick 60 Hz. 420 px = ~2x radius terlihat, masih jauh di luar layar.
## Fauna WANDER di 420-2000 px tick 15 Hz (delta terakumulasi), >2000 px 5 Hz.
## Boar yang mengejar/raid/provoke/flee tetap tick penuh lewat `must_run_full`.
const LOD_NEAR_DIST_SQ := 420.0 * 420.0
const LOD_FAR_DIST_SQ := 2000.0 * 2000.0
const LOD_VISUAL_DIST_SQ := 700.0 * 700.0
const LOD_MED_STEP := 4
const LOD_FAR_STEP := 12

static var _fire_cache_frame: int = -1
static var _fire_cache_tree_id: int = 0
static var _fire_cache: Array = []

@export var config: FaunaConfig
@export var clock: Node
## Opsional; default node pertama di grup "player".
@export var player: Node

var health: HealthComponent
var temperament: int = Temperament.NEUTRAL
var raid_camp: bool = false
## Arah hadap terakhir untuk animasi 4 arah (dibaca VisualDriver.owner_facing).
var facing_direction: Vector2 = Vector2.DOWN

## Bisa diganti tes dengan RNG ber-seed.
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _provoked: bool = false
## Debug (GatherDebug F6): paksa HOSTILE walau siang.
var forced_hostile: bool = false
var _freeze_remaining: float = 0.0
var _provoke_elapsed: float = 0.0
var _knockback_remaining: float = 0.0
var _knockback_velocity: Vector2 = Vector2.ZERO
var _dying: bool = false
## D5: durasi animasi mati sebelum queue_free (0 = langsung).
@export var death_sequence_time: float = 0.25
var _speed_modifiers: Dictionary = {}
var _attack_modifiers: Dictionary = {}
var _damage_multiplier: float = 1.0
var _home: Vector2 = Vector2.ZERO
var _wander_target: Vector2 = Vector2.ZERO
var _wander_pause: float = 0.0
var _flee_remaining: float = 0.0
var _flee_elapsed: float = 0.0
var _flee_direction: Vector2 = Vector2.ZERO
var _flash_remaining: float = 0.0
var _visual: Polygon2D
var _hp_bar: ProgressBar
## Fase 2C: sisa detik bar HP tetap terlihat sejak damage terakhir.
var _hp_bar_timeout: float = 0.0
var _ready_done: bool = false
var _pickup_scene: PackedScene
## Mission 11: perpindahan yang diterapkan BodySeparation pada tick terakhir
## (dibaca PhysicsTraceRecorder; tidak mengubah perilaku).
var last_separation: Vector2 = Vector2.ZERO
var _cached_body_radius: float = -1.0
var _cached_player_receiver: PlayerDamageReceiver
var _cached_player_owner_id: int = 0
var _cached_player_radius: float = -1.0
## Fase 1: kontak ke pemain hanya bergantung pada radius, bukan posisi, jadi
## cukup dihitung ulang saat pemain (atau radiusnya) berganti.
var _cached_contact_distance: float = -1.0
var _cached_contact_player_id: int = 0
## Fase 1: cache StatsComponent pemain untuk _player_alive() per tick.
var _cached_player_stats: StatsComponent
var _cached_player_stats_id: int = 0
var _cached_visual_slot: VisualSlot
var _cached_visual_driver: Node
var _lod_accum: float = 0.0
var _lod_visual_active: bool = true


func _enter_tree() -> void:
	add_to_group(GROUP)


func _ready() -> void:
	_apply_body_profile()
	ensure_ready()


## Mission 10 Phase 4: profil massa per spesies (satu baris, additive).
func _apply_body_profile() -> void:
	var profile_id: StringName = &""
	if self is IslandDeer:
		profile_id = &"island_deer"
	elif self is WildBoar:
		profile_id = &"wild_boar"
	if profile_id == &"":
		return
	var path := "res://src/data/configs/physics/body_%s.tres" % profile_id
	if ResourceLoader.exists(path):
		BodyProfileApplier.apply(self, load(path) as BodyProfile)


func _physics_process(delta: float) -> void:
	ensure_ready()
	var raw_player := _raw_player()
	var dist_sq := INF
	if raw_player is Node2D:
		dist_sq = global_position.distance_squared_to((raw_player as Node2D).global_position)
	_set_visual_lod_active(dist_sq <= LOD_VISUAL_DIST_SQ)

	var must_run_full := raid_camp or _provoked or _flee_remaining > 0.0 or _knockback_remaining > 0.0 \
		or _freeze_remaining > 0.0 or _flash_remaining > 0.0 or not _is_lod_idle()
	if must_run_full or dist_sq <= LOD_NEAR_DIST_SQ:
		var step_delta := delta + _lod_accum
		_lod_accum = 0.0
		tick(step_delta)
		return

	var step := LOD_FAR_STEP if dist_sq > LOD_FAR_DIST_SQ else LOD_MED_STEP
	_lod_accum += delta
	if (Engine.get_physics_frames() + get_instance_id()) % step != 0:
		return
	var batched_delta := _lod_accum
	_lod_accum = 0.0
	tick(batched_delta)


func _is_lod_idle() -> bool:
	return true


func _set_visual_lod_active(active: bool) -> void:
	if _lod_visual_active == active:
		return
	_lod_visual_active = active
	if _cached_visual_slot != null and is_instance_valid(_cached_visual_slot):
		_cached_visual_slot.set_process(active)
		var art := _cached_visual_slot.get_art()
		if art is AnimatedSprite2D:
			if active:
				(art as AnimatedSprite2D).play()
			else:
				(art as AnimatedSprite2D).pause()
	if _cached_visual_driver != null and is_instance_valid(_cached_visual_driver):
		_cached_visual_driver.set_process(active)


## Satu tick publik (dipanggil _physics_process dan tes).
func tick(delta: float) -> void:
	ensure_ready()
	if delta <= 0.0:
		return
	if _freeze_remaining > 0.0:
		_freeze_remaining = maxf(_freeze_remaining - delta, 0.0)
		return
	if _knockback_remaining > 0.0:
		# Mission 9: dorongan lewat fisika (bukan tulis global_position langsung)
		# supaya dinding/pagar/pemain tetap dihormati.
		var step := minf(delta, _knockback_remaining)
		move_and_collide(_knockback_velocity * step)
		_knockback_remaining = maxf(_knockback_remaining - delta, 0.0)
	health.tick(delta)
	_tick_hp_bar(delta)
	_tick_flash(delta)
	_update_dazzle()
	var active_player := _find_player()
	# Mission 10 Phase 4: jaring pengaman anti-tumpuk, dihormati dinding/sungai.
	last_separation = BodySeparation.apply(self, delta, active_player)

	if _flee_remaining > 0.0:
		_tick_flee(delta)
	else:
		_update_behavior(delta)
	if velocity.length_squared() > 1.0:
		facing_direction = velocity.normalized()


## Dipanggil sekali; aman dipanggil berkali-kali.
func ensure_ready() -> void:
	if _ready_done:
		return
	_ready_done = true
	if config == null:
		config = FaunaConfig.new()
	if clock == null:
		clock = get_node_or_null("/root/DayNightManager")
	if player == null:
		player = _find_player()
	_home = global_position
	motion_mode = MOTION_MODE_FLOATING
	platform_on_leave = PLATFORM_ON_LEAVE_DO_NOTHING
	platform_floor_layers = 0
	platform_wall_layers = 0
	collision_layer = PhysicsLayers.FAUNA_BODY if config.blocks_player else 0
	var mask := PhysicsLayers.WORLD | PhysicsLayers.FENCE_LAYER | PhysicsLayers.FAUNA_BODY
	if config.blocks_player:
		mask |= PhysicsLayers.PLAYER_BODY
	collision_mask = mask
	_ensure_health()
	_ensure_visual()
	# Fase 1: HP bar dibuat lazily saat pertama kali dibutuhkan (damage atau
	# get_hp_bar()). Dulu setiap fauna menumbuhkan satu Control tree penuh saat
	# spawn, padahal mayoritas tidak pernah terlihat.
	_cached_body_radius = BodySeparation.radius_of(self)
	_wander_pause = _random_pause()


# --- Read API ---------------------------------------------------------------

func get_health() -> HealthComponent:
	ensure_ready()
	return health


## Bar HP kecil di atas hewan; hanya terlihat setelah terkena damage dan
## hilang lagi setelah `config.hp_bar_hide_seconds` tanpa damage (Fase 2C).
func get_hp_bar() -> ProgressBar:
	ensure_ready()
	_ensure_hp_bar()
	return _hp_bar


func is_hp_bar_visible() -> bool:
	return _hp_bar != null and _hp_bar.visible


func get_temperament() -> int:
	return temperament


func is_provoked() -> bool:
	return _provoked


func can_be_auto_targeted() -> bool:
	return temperament == Temperament.HOSTILE or _provoked


func get_speed_factor() -> float:
	var factor := 1.0
	for source in _speed_modifiers:
		factor *= float(_speed_modifiers[source])
	return factor


func get_attack_speed_factor() -> float:
	var factor := 1.0
	for source in _attack_modifiers:
		factor *= float(_attack_modifiers[source])
	return factor


func get_damage_multiplier() -> float:
	return _damage_multiplier


func get_move_speed() -> float:
	ensure_ready()
	var base_speed := config.move_speed_day
	if _is_night():
		base_speed = config.move_speed_night
	return base_speed * get_speed_factor()


func is_fleeing() -> bool:
	return _flee_remaining > 0.0


## Mission 9 fase 4: pengali radius deteksi terhadap `target`. Pemain yang
## jongkok melaporkan `get_stealth_multiplier()` < 1 sehingga fauna baru
## menyadarinya dari jarak lebih dekat. Target lain selalu 1.0.
func get_detection_multiplier(target: Node) -> float:
	if target == null or not target.has_method(&"get_stealth_multiplier"):
		return 1.0
	return clampf(float(target.call(&"get_stealth_multiplier")), 0.05, 1.0)


# --- Modifier ---------------------------------------------------------------

func set_speed_modifier(source: StringName, multiplier: float) -> void:
	_speed_modifiers[source] = maxf(multiplier, 0.0)


func clear_speed_modifier(source: StringName) -> void:
	_speed_modifiers.erase(source)


func set_attack_speed_modifier(source: StringName, multiplier: float) -> void:
	_attack_modifiers[source] = maxf(multiplier, 0.0)


func clear_attack_speed_modifier(source: StringName) -> void:
	_attack_modifiers.erase(source)


# --- Temperament / scaling --------------------------------------------------

func provoke(source: Node) -> void:
	_provoke_elapsed = 0.0
	if _provoked:
		return
	_provoked = true
	_on_provoked(source)
	provoked(source)


## Hook untuk subclass/sinyal masa depan.
func provoked(_source: Node) -> void:
	pass


## Hentikan provoke tanpa menyentuh temperament (dipakai saat malam berakhir).
func clear_provoke() -> void:
	_provoked = false


func reset_provoke_calm() -> void:
	_provoke_elapsed = 0.0


func tick_provoke(delta: float) -> void:
	_provoke_elapsed += delta


func get_provoke_elapsed() -> float:
	return _provoke_elapsed


## HitStop lokal (juice): fauna melewati tick selama `seconds`.
func freeze_for(seconds: float) -> void:
	_freeze_remaining = maxf(_freeze_remaining, seconds)


func is_frozen() -> bool:
	return _freeze_remaining > 0.0


## D5: dorongan visual/kinematik diterapkan di tick. Diabaikan saat dash/telegraph.
## Mission 9: perpindahan dikali `config.knockback_resistance`.
func apply_knockback(direction: Vector2, distance: float, duration: float) -> void:
	if direction.length_squared() <= 0.0001 or distance <= 0.0 or duration <= 0.0:
		return
	if is_knockback_ignored():
		return
	ensure_ready()
	# Profil massa (Mission 10) adalah sumber utama; config tetap jadi cadangan.
	var multiplier := BodyProfileApplier.knockback_multiplier(self, config.knockback_resistance)
	var scaled := distance * maxf(multiplier, 0.0)
	if scaled <= 0.0:
		return
	_knockback_remaining = duration
	_knockback_velocity = direction.normalized() * (scaled / duration)


## Hook subclass: dash/telegraph kebal knockback.
func is_knockback_ignored() -> bool:
	return false


func is_knocked_back() -> bool:
	return _knockback_remaining > 0.0


## Radius badan dari CollisionShape2D pertama (CircleShape2D); default 12 px.
func get_body_radius() -> float:
	return _radius_of(self)


func is_dying() -> bool:
	return _dying


func set_temperament(value: int) -> void:
	temperament = value


## HP dijaga rasionya saat multiplier malam berubah.
func apply_night_scaling(hp_multiplier: float, damage_multiplier: float) -> void:
	ensure_ready()
	_damage_multiplier = damage_multiplier
	health.set_max_hp_keeping_ratio(config.max_hp * hp_multiplier)


func reset_night_scaling() -> void:
	ensure_ready()
	_damage_multiplier = 1.0
	health.set_max_hp_keeping_ratio(config.max_hp)
	_provoked = false
	raid_camp = false
	if temperament == Temperament.HOSTILE:
		temperament = Temperament.NEUTRAL


# --- Flee -------------------------------------------------------------------

## Kabur menjauh dari `from_position` selama `duration` detik.
func begin_flee(from_position: Vector2, duration: float) -> void:
	var away := global_position - from_position
	if away.length_squared() < 0.0001:
		away = Vector2.RIGHT
	_flee_direction = away.normalized()
	_flee_remaining = duration
	_flee_elapsed = 0.0


func stop_flee() -> void:
	_flee_remaining = 0.0


# --- Loot -------------------------------------------------------------------

## Jatuhkan item ke dunia sebagai ItemPickup. Dipanggil sekali saat mati.
func drop_loot() -> void:
	if config == null or config.loot_ids.is_empty():
		return
	var tree := get_tree()
	if tree == null:
		return
	var spawn_parent: Node = tree.current_scene if tree.current_scene != null else get_parent()
	if spawn_parent == null:
		return
	if _pickup_scene == null:
		_pickup_scene = load(PICKUP_SCENE_PATH) as PackedScene
	if _pickup_scene == null:
		return
	for index in config.loot_ids.size():
		var item := ItemCatalog.get_by_id(StringName(config.loot_ids[index]))
		if item == null:
			continue
		var count := 1
		if index < config.loot_counts.size():
			count = maxi(int(config.loot_counts[index]), 1)
		var pickup := _pickup_scene.instantiate()
		if pickup is ItemPickup:
			(pickup as ItemPickup).item = item
			(pickup as ItemPickup).count = count
		spawn_parent.add_child(pickup)
		if pickup is Node2D:
			var spread := Vector2.ZERO
			if config.loot_ids.size() > 1:
				var half := float(config.loot_ids.size() - 1) * 0.5
				spread = Vector2((float(index) - half) * 20.0, 0.0)
			(pickup as Node2D).global_position = global_position + spread


# --- Visual -----------------------------------------------------------------

func flash_hit() -> void:
	_flash_remaining = 0.12
	if _visual != null:
		_visual.modulate = Color(1.6, 0.7, 0.7, 1.0)


# --- Internal ---------------------------------------------------------------

func _ensure_health() -> void:
	if health != null and is_instance_valid(health):
		return
	health = HealthComponent.new()
	health.name = "HealthComponent"
	add_child(health)
	health.setup(config.max_hp)
	if not health.died.is_connected(_on_health_died):
		health.died.connect(_on_health_died)
	if not health.damaged.is_connected(_on_health_damaged):
		health.damaged.connect(_on_health_damaged)


func _ensure_visual() -> void:
	if _visual != null and is_instance_valid(_visual):
		return
	_visual = get_node_or_null("Visual") as Polygon2D
	if _visual == null:
		_visual = Polygon2D.new()
		_visual.name = "Visual"
		_visual.color = Color(0.55, 0.4, 0.28, 1.0)
		_visual.polygon = PackedVector2Array([
			Vector2(-12, -8), Vector2(12, -8), Vector2(14, 6), Vector2(-14, 6)
		])
		add_child(_visual)
	var key := visual_key()
	if not String(key).is_empty():
		_cached_visual_slot = VisualSlot.attach(self, key, [_visual], null, FaunaVisual.new())
		if _cached_visual_slot != null:
			_cached_visual_driver = _cached_visual_slot.get_node_or_null("Driver")


## Kunci slot aset fauna; diisi subclass (wild_boar / island_deer).
func visual_key() -> StringName:
	return &""


func _on_health_damaged(_amount: float, source: Node) -> void:
	provoke(source)
	flash_hit()
	_hp_bar_timeout = maxf(config.hp_bar_hide_seconds, 0.0) if config != null else 0.0
	_ensure_hp_bar()
	_refresh_hp_bar()


func _on_health_died(_source: Node) -> void:
	drop_loot()
	velocity = Vector2.ZERO
	died.emit(self)
	_start_death_sequence()


## D5: shrink + spin + fade 0.25 s sebelum bebas; loot sudah jatuh di atas.
## Animasi mati memakai "jasad" visual terpisah supaya fauna asli tetap langsung
## dibebaskan: kuota/spawn/soak tidak bergeser sama sekali (D5).
func _start_death_sequence() -> void:
	_dying = true
	_spawn_corpse()
	queue_free()


func _spawn_corpse() -> void:
	if death_sequence_time <= 0.0 or not is_inside_tree():
		return
	var parent := get_parent()
	if parent == null:
		return
	var corpse := Node2D.new()
	corpse.name = "FaunaCorpse"
	var death_art := _death_art()
	if death_art != null:
		corpse.add_child(death_art)
	elif _visual != null:
		var copy := _visual.duplicate()
		if copy is Node2D:
			(copy as Node2D).position = Vector2.ZERO
			corpse.add_child(copy)
	corpse.global_position = global_position
	corpse.rotation = rotation
	parent.add_child(corpse)
	var tween := corpse.create_tween()
	tween.set_parallel(true)
	tween.tween_property(corpse, "scale", Vector2(0.2, 0.2), death_sequence_time)
	tween.tween_property(corpse, "rotation", rotation + TAU * 0.5, death_sequence_time)
	tween.tween_property(corpse, "modulate:a", 0.0, death_sequence_time)
	tween.chain().tween_callback(corpse.queue_free)


## Art jasad: salinan node art dalam state death bila slot punya art.
func _death_art() -> Node2D:
	var slot := get_node_or_null("VisualSlot") as VisualSlot
	if slot == null or not slot.is_showing_art() or not slot.has_state(&"death"):
		return null
	slot.set_state(&"death", slot.get_direction())
	var art := slot.duplicate_art()
	if art == null:
		return null
	art.position = Vector2.ZERO
	art.rotation = 0.0
	art.scale = Vector2.ONE
	return art


func _update_behavior(delta: float) -> void:
	_wander(delta)


func _on_provoked(_source: Node) -> void:
	pass


const ENEMY_HP_BAR_SCENE: PackedScene = preload("res://src/ui/hud/fx/enemy_hp_bar.tscn")

var _hp_bar_root: Control


func _ensure_hp_bar() -> void:
	if _hp_bar != null and is_instance_valid(_hp_bar):
		return
	var existing_root := get_node_or_null("HpBar")
	if existing_root is Control and not (existing_root is ProgressBar):
		_hp_bar_root = existing_root as Control
		_hp_bar = _hp_bar_root.get_node_or_null("BarArea/Content/Bar") as ProgressBar
	elif existing_root is ProgressBar:
		_hp_bar = existing_root as ProgressBar
		_hp_bar_root = _hp_bar
	else:
		var inst := ENEMY_HP_BAR_SCENE.instantiate() as Control
		if inst != null:
			inst.name = "HpBar"
			add_child(inst)
			_hp_bar_root = inst
			_hp_bar = inst.get_node_or_null("BarArea/Content/Bar") as ProgressBar
		if _hp_bar == null:
			_hp_bar = ProgressBar.new()
			_hp_bar.name = "HpBar"
			add_child(_hp_bar)
			_hp_bar_root = _hp_bar
	_refresh_hp_bar()


func _refresh_hp_bar() -> void:
	if _hp_bar == null:
		return
	var max_hp := maxf(health.get_max_hp(), 1.0)
	var current_hp := clampf(health.get_current_hp(), 0.0, max_hp)
	_hp_bar.max_value = max_hp
	_hp_bar.value = current_hp
	var damaged := current_hp < health.get_max_hp()
	var shown := damaged and _hp_bar_timeout > 0.0
	_hp_bar.visible = shown
	if _hp_bar_root != null and _hp_bar_root != _hp_bar:
		_hp_bar_root.visible = shown


## Fase 2C: setelah `hp_bar_hide_seconds` tanpa damage, bar disembunyikan
## walau HP masih di bawah maksimum.
func _tick_hp_bar(delta: float) -> void:
	if _hp_bar_timeout <= 0.0:
		return
	_hp_bar_timeout = maxf(_hp_bar_timeout - delta, 0.0)
	if _hp_bar_timeout <= 0.0:
		_refresh_hp_bar()


func _tick_flash(delta: float) -> void:
	if _flash_remaining <= 0.0:
		return
	_flash_remaining -= delta
	if _flash_remaining <= 0.0 and _visual != null:
		_visual.modulate = Color(1.0, 1.0, 1.0, 1.0)


func _update_dazzle() -> void:
	var fires := _lit_fires()
	# Fase 1: mayoritas fauna tidak dekat api menyala. Jangan sentuh Dictionary
	# modifier bila tidak ada api dan status dazzle memang sudah bersih.
	if fires.is_empty() and not _speed_modifiers.has(DAZZLE_SOURCE):
		return
	var dazzled := false
	for entry in fires:
		var fire_pos: Vector2 = entry[0]
		var radius_sq: float = entry[1]
		if global_position.distance_squared_to(fire_pos) <= radius_sq:
			dazzled = true
			break
	if dazzled == _speed_modifiers.has(DAZZLE_SOURCE):
		return
	if dazzled:
		set_speed_modifier(DAZZLE_SOURCE, DAZZLE_SPEED)
		set_attack_speed_modifier(DAZZLE_SOURCE, DAZZLE_ATTACK)
	else:
		clear_speed_modifier(DAZZLE_SOURCE)
		clear_attack_speed_modifier(DAZZLE_SOURCE)


func _lit_fires() -> Array:
	var tree := get_tree()
	if tree == null:
		return []
	if Engine.is_in_physics_frame():
		var frame := Engine.get_physics_frames()
		var tree_id := tree.get_instance_id()
		if _fire_cache_frame == frame and _fire_cache_tree_id == tree_id:
			return _fire_cache
		_fire_cache_frame = frame
		_fire_cache_tree_id = tree_id
		_fire_cache = _collect_lit_fires(tree)
		return _fire_cache
	return _collect_lit_fires(tree)


static func _collect_lit_fires(tree: SceneTree) -> Array:
	var result: Array = []
	for node in tree.get_nodes_in_group(STRUCTURE_GROUP):
		var fire := node as Campfire
		if fire == null or not is_instance_valid(fire) or not fire.is_lit():
			continue
		var r := fire.get_dazzle_radius()
		result.append([fire.global_position, r * r])
	return result


func _tick_flee(delta: float) -> void:
	_flee_remaining = maxf(_flee_remaining - delta, 0.0)
	_flee_elapsed += delta
	var target := _find_player()
	var far_enough := target is Node2D and global_position.distance_to((target as Node2D).global_position) >= config.flee_despawn_distance
	if far_enough or _flee_elapsed >= config.flee_despawn_timeout:
		despawn()
		return
	move_in_direction(_flee_direction, get_move_speed() * 1.2, delta)


func despawn() -> void:
	velocity = Vector2.ZERO
	queue_free()


## Gerak satu langkah dengan collision dinding.
func move_in_direction(direction: Vector2, speed: float, _delta: float) -> void:
	if direction.length_squared() <= 0.0001 or speed <= 0.0:
		# Fase 1: move_and_slide() dengan kecepatan nol tetap memicu shape cast
		# badan setiap tick (fauna sering berhenti saat mengembara/waspada).
		# Mode gerak fauna FLOATING dengan platform layer 0, jadi tidak ada
		# gerak platform yang hilang.
		velocity = Vector2.ZERO
		return
	velocity = direction.normalized() * speed
	move_and_slide()


func face(direction: Vector2) -> void:
	if direction.length_squared() <= 0.0001:
		return
	rotation = 0.0
	scale.x = absf(scale.x) * (1.0 if direction.x >= 0.0 else -1.0)


## Mission 11: badan fauna ini sudah menempel badan pemain (<= jarak kontak).
## Dipakai state non-chasing supaya AI tidak terus menggerakkan badan saat
## pemain menempel; tanpa itu pemain tidak pernah benar-benar terhalang.
func is_touching_player() -> bool:
	var target := _find_player()
	if not (target is Node2D):
		return false
	var contact := get_contact_distance_to_player()
	return global_position.distance_squared_to((target as Node2D).global_position) <= contact * contact


func _wander(delta: float) -> void:
	# Mission 11 (Block A): WANDER/NEUTRAL tidak boleh menggerakkan badan saat
	# menempel pemain. Dulu babi tetap berjalan, jadi pemain mengikuti babi yang
	# bergerak (terasa seperti terseret tanpa massa). Contact-stop dan chase
	# hanya milik CHASE/BITE/DASH_TELEGRAPH/DASH.
	if is_touching_player():
		move_in_direction(Vector2.ZERO, 0.0, delta)
		return
	if _wander_pause > 0.0:
		_wander_pause = maxf(_wander_pause - delta, 0.0)
		move_in_direction(Vector2.ZERO, 0.0, delta)
		return

	if _wander_target == Vector2.ZERO:
		_wander_target = _random_wander_point()
	var offset := _wander_target - global_position
	if offset.length() <= 8.0:
		_wander_target = Vector2.ZERO
		_wander_pause = _random_pause()
		move_in_direction(Vector2.ZERO, 0.0, delta)
		return
	move_in_direction(offset, get_move_speed() * config.wander_speed_factor, delta)


func _random_wander_point() -> Vector2:
	var angle := rng.randf() * TAU
	var radius := rng.randf_range(16.0, maxf(config.wander_radius, 16.0))
	return _home + Vector2(cos(angle), sin(angle)) * radius


func _random_pause() -> float:
	var low := minf(config.wander_pause_min, config.wander_pause_max)
	var high := maxf(config.wander_pause_min, config.wander_pause_max)
	return rng.randf_range(low, high)


func _raw_player() -> Node:
	if player == null or not is_instance_valid(player):
		var tree := get_tree()
		if tree == null:
			return null
		player = tree.get_first_node_in_group(PLAYER_GROUP)
	if player == null or not is_instance_valid(player):
		return null
	return player


func _find_player() -> Node:
	var target := _raw_player()
	if target == null:
		return null
	# Mission 9: selama perlindungan respawn fauna tidak memilih pemain.
	if _player_is_protected(target):
		return null
	return target


func _player_is_protected(target: Node) -> bool:
	var tid := target.get_instance_id()
	if _cached_player_owner_id != tid or not is_instance_valid(_cached_player_receiver):
		_cached_player_owner_id = tid
		_cached_player_receiver = target.get_node_or_null(DAMAGE_RECEIVER_NAME) as PlayerDamageReceiver
	if _cached_player_receiver == null:
		return false
	if _cached_player_receiver.run_config != null and not _cached_player_receiver.run_config.protection_ignored_by_enemies:
		return false
	return _cached_player_receiver.is_protected()


func get_player_receiver() -> PlayerDamageReceiver:
	var target := _find_player()
	if target == null:
		return null
	var tid := target.get_instance_id()
	if _cached_player_owner_id != tid or not is_instance_valid(_cached_player_receiver):
		_cached_player_owner_id = tid
		_cached_player_receiver = target.get_node_or_null(DAMAGE_RECEIVER_NAME) as PlayerDamageReceiver
	return _cached_player_receiver


## Jarak menempel ke pemain (radius badan fauna + radius pemain + extra).
func get_contact_distance_to_player() -> float:
	ensure_ready()
	var active_player := _find_player()
	var player_id := active_player.get_instance_id() if active_player != null else 0
	if _cached_contact_distance >= 0.0 and _cached_contact_player_id == player_id:
		return _cached_contact_distance
	if player_id != _cached_contact_player_id:
		_cached_player_radius = -1.0
	var extra := config.contact_stop_extra
	var profile := BodyProfileApplier.profile_of(self)
	if profile != null:
		extra = profile.contact_stop_extra
	var player_radius := 12.0
	if active_player != null:
		if _cached_player_radius < 0.0:
			_cached_player_radius = BodySeparation.radius_of(active_player)
		player_radius = _cached_player_radius
	_cached_contact_player_id = player_id
	_cached_contact_distance = player_radius + get_body_radius() + maxf(extra, 0.0)
	return _cached_contact_distance


## Fase 1: StatsComponent pemain dipakai beberapa kali per tick (target, alive,
## dash); cache per instance pemain agar tidak ada get_node_or_null berulang.
func get_player_stats() -> StatsComponent:
	var target := _find_player()
	if target == null:
		return null
	var tid := target.get_instance_id()
	if _cached_player_stats_id != tid or not is_instance_valid(_cached_player_stats):
		_cached_player_stats_id = tid
		_cached_player_stats = target.get_node_or_null("StatsComponent") as StatsComponent
	return _cached_player_stats


## Satu jalur radius untuk fauna ini maupun target lain (pemain).
func _radius_of(node: Node) -> float:
	if node == self and _cached_body_radius > 0.0:
		return _cached_body_radius
	return BodySeparation.radius_of(node)


func _is_night() -> bool:
	if clock != null and clock.has_method(&"is_night"):
		return bool(clock.is_night())
	return false


func get_day() -> int:
	if clock != null and clock.has_method(&"get_current_day"):
		return int(clock.get_current_day())
	return 1


func get_time_scale() -> float:
	if clock != null and clock.has_method(&"get_time_scale"):
		return float(clock.get_time_scale())
	return 1.0


func nearest_structure() -> CampStructure:
	var tree := get_tree()
	if tree == null:
		return null
	# Fase 1: pemindaian linear tanpa Array/sort_custom/lambda. Struktur camp
	# hanya beberapa, dan ini dipanggil 1-2 kali per tick per boar.
	var best: CampStructure = null
	var best_priority := INF
	for node in tree.get_nodes_in_group(STRUCTURE_GROUP):
		var structure := node as CampStructure
		if structure == null or not is_instance_valid(structure):
			continue
		if structure.get_current_hp() <= 0.0:
			continue
		var priority := structure.get_aggro_priority()
		if priority < best_priority:
			best_priority = priority
			best = structure
	return best
