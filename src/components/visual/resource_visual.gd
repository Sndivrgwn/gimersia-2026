class_name ResourceVisual
extends VisualDriver

## Driver animasi node resource: full / depleted.


func bind() -> void:
	if owner_node == null:
		return
	if owner_node.has_signal(&"visibility_changed") and not owner_node.visibility_changed.is_connected(_sync_state):
		owner_node.visibility_changed.connect(_sync_state)
	if owner_node.has_signal(&"gathered") and not owner_node.gathered.is_connected(_on_gathered):
		owner_node.gathered.connect(_on_gathered)
	_sync_state()
	set_process(false)


func step(_delta: float) -> void:
	_sync_state()


func _on_gathered(_definition: ResourceNodeDefinition, _amount: int, _interactor: Node) -> void:
	_sync_state()


func _sync_state() -> void:
	if owner_node == null or not owner_node.has_method(&"is_depleted"):
		return
	push(VisualStateMap.resource_state(bool(owner_node.call(&"is_depleted"))))
