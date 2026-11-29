class_name PlayerVisual
extends VisualDriver

## Driver animasi pemain: idle/walk/sprint/attack/hurt/death + arah hadap.

const HURT_TIME := 0.5
const ATTACK_TIME := 0.36

var _hurt_remaining: float = 0.0
var _attack_remaining: float = 0.0
var _dead: bool = false
var _attack_dir: StringName = &""
var _combat: Node
var _receiver: Node
var _death: Node
var _death_corpse: Node2D


func bind() -> void:
	if owner_node == null:
		return
	if _combat == null or not is_instance_valid(_combat):
		_combat = owner_node.get_node_or_null("CombatComponent")
	if _combat != null:
		if _combat.has_signal(&"swing") and not _combat.swing.is_connected(_on_swing):
			_combat.swing.connect(_on_swing)
		if _combat.has_signal(&"hit_dealt") and not _combat.hit_dealt.is_connected(_on_hit_dealt):
			_combat.hit_dealt.connect(_on_hit_dealt)
	if _receiver == null or not is_instance_valid(_receiver):
		_receiver = owner_node.get_node_or_null("PlayerDamageReceiver")
	if _receiver != null and _receiver.has_signal(&"damaged") and not _receiver.damaged.is_connected(_on_damaged):
		_receiver.damaged.connect(_on_damaged)
	if _death == null or not is_instance_valid(_death):
		_death = sibling("DeathController")
	if _death != null:
		if _death.has_signal(&"died") and not _death.died.is_connected(_on_died):
			_death.died.connect(_on_died)
		if _death.has_signal(&"respawned") and not _death.respawned.is_connected(_on_respawned):
			_death.respawned.connect(_on_respawned)


func _exit_tree() -> void:
	_clear_death_corpse(false)


func step(delta: float) -> void:
	if _combat == null or _receiver == null or _death == null:
		bind()
	_hurt_remaining = maxf(_hurt_remaining - delta, 0.0)
	_attack_remaining = maxf(_attack_remaining - delta, 0.0)
	if _attack_remaining <= 0.0:
		_attack_dir = &""

	var moving := owner_velocity().length_squared() > 1.0
	var state := VisualStateMap.player_state(
		_dead,
		_hurt_remaining > 0.0,
		_attack_remaining > 0.0,
		moving,
		_is_sprinting(),
		_is_swimming()
	)
	var dir := _attack_dir if (state == &"attack" and not String(_attack_dir).is_empty()) else owner_facing(_last_dir)
	push(state, dir)


func is_dead() -> bool:
	return _dead


# --- Internal ---------------------------------------------------------------

func _is_sprinting() -> bool:
	if owner_node != null and owner_node.has_method(&"is_sprinting"):
		return bool(owner_node.call(&"is_sprinting"))
	return false


func _is_swimming() -> bool:
	if owner_node != null and owner_node.has_method(&"is_wading"):
		return bool(owner_node.call(&"is_wading"))
	return false


func _trigger_attack(aim: Vector2) -> void:
	if _dead:
		return
	var dir := Dir4.from_vector(aim, owner_facing(_last_dir)) if aim.length_squared() > 0.0001 else owner_facing(_last_dir)
	_attack_dir = dir
	var dur := slot.get_state_duration(&"attack", dir) if slot != null else 0.0
	_attack_remaining = maxf(dur, ATTACK_TIME)
	if _hurt_remaining <= 0.0:
		if _last_state == &"attack" and _last_dir == dir and slot != null:
			slot.replay()
		else:
			push(&"attack", dir)


func _on_swing(aim: Vector2, _hits: int) -> void:
	_trigger_attack(aim)


func _on_hit_dealt(target: Node, _damage: float) -> void:
	if _attack_remaining > 0.05:
		return
	var aim := Vector2.ZERO
	if target is Node2D and owner_node is Node2D:
		aim = (target as Node2D).global_position - (owner_node as Node2D).global_position
	_trigger_attack(aim)


func _on_damaged(_amount: float, _source: Node) -> void:
	if _dead:
		return
	var dir := owner_facing(_last_dir)
	var dur := slot.get_state_duration(&"hurt", dir) if slot != null else 0.0
	_hurt_remaining = maxf(dur, HURT_TIME)
	if _last_state == &"hurt" and _last_dir == dir and slot != null:
		slot.replay()
	else:
		push(&"hurt", dir)


func _on_died(_respawns_remaining: int) -> void:
	_dead = true
	_hurt_remaining = 0.0
	_attack_remaining = 0.0
	_attack_dir = &""
	var dir := owner_facing(_last_dir)
	push(&"death", dir)
	_spawn_death_corpse()


func _on_respawned() -> void:
	_clear_death_corpse(true)
	_dead = false
	_hurt_remaining = 0.0
	_attack_remaining = 0.0
	_attack_dir = &""


func _spawn_death_corpse() -> void:
	_clear_death_corpse(true)
	if slot == null or not slot.is_showing_art() or owner_node == null:
		return
	var parent := owner_node.get_parent()
	if parent == null:
		return
	var art := slot.duplicate_art()
	if art == null:
		return
	var corpse := Node2D.new()
	corpse.name = "PlayerDeathCorpse"
	corpse.process_mode = Node.PROCESS_MODE_ALWAYS
	if owner_node is Node2D:
		corpse.global_position = (owner_node as Node2D).global_position
	if owner_node is CanvasItem:
		corpse.z_index = (owner_node as CanvasItem).z_index
	art.modulate = Color.WHITE
	art.position = Vector2.ZERO
	art.rotation = 0.0
	art.visible = true
	art.process_mode = Node.PROCESS_MODE_ALWAYS
	corpse.add_child(art)
	parent.add_child(corpse)
	_death_corpse = corpse
	if art is AnimatedSprite2D:
		var anim := art as AnimatedSprite2D
		anim.frame = 0
		anim.frame_progress = 0.0
		anim.play()


func _clear_death_corpse(immediate: bool = false) -> void:
	if _death_corpse != null and is_instance_valid(_death_corpse):
		if immediate:
			if _death_corpse.get_parent() != null:
				_death_corpse.get_parent().remove_child(_death_corpse)
			_death_corpse.free()
		else:
			_death_corpse.queue_free()
	_death_corpse = null
