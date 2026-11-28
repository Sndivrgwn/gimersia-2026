class_name ProtectionHUD
extends CanvasLayer

## Mission 9: label baca-saja "Perlindungan N dtk" selama perlindungan respawn.
## Tidak menulis state gameplay apa pun; hanya membaca PlayerDamageReceiver.

const PREFIX := "Perlindungan"
const SCENE_PATH := "res://src/ui/hud/protection/protection_hud.tscn"

@export var receiver: PlayerDamageReceiver

var _panel: Control
var _label: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 11
	_bind_ui()
	_find_receiver()
	tick(0.0)


func _process(delta: float) -> void:
	tick(delta)


func tick(_delta: float) -> void:
	_find_receiver()
	if receiver == null or not receiver.is_protected():
		_set_visible(false)
		return
	var seconds := int(ceil(receiver.get_protection_remaining()))
	if _label != null:
		_label.text = "%s %d dtk" % [PREFIX, maxi(seconds, 1)]
	_set_visible(true)


func get_text() -> String:
	return _label.text if _label != null else ""


func is_showing() -> bool:
	return _panel != null and _panel.visible


func _set_visible(shown: bool) -> void:
	if _panel != null:
		_panel.visible = shown


func _bind_ui() -> void:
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
	_label = get_node_or_null("Root/Panel/Label") as Label
	_set_visible(false)


func _clear_owner_recursive(node: Node) -> void:
	node.owner = null
	for child in node.get_children():
		_clear_owner_recursive(child)


func _find_receiver() -> void:
	if receiver != null and is_instance_valid(receiver):
		return
	var tree := get_tree()
	if tree == null:
		return
	var player := tree.get_first_node_in_group(&"player")
	if player == null:
		return
	receiver = player.get_node_or_null("PlayerDamageReceiver") as PlayerDamageReceiver
