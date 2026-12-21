extends Node3D

@onready var respawn_timer_node: Timer = $item_respawn_timer

@export var pickup_scene: PackedScene
@export var respawn_time: float = 60.0
@export var auto_spawn_on_start: bool = true

var _current_pickup: Node = null

func _ready() -> void:
	respawn_timer_node.wait_time = respawn_time
	respawn_timer_node.one_shot = true
	respawn_timer_node.timeout.connect(_on_respawn_timer_timeout)

	if auto_spawn_on_start:
		_spawn_pickup()

func _spawn_pickup() -> void:
	if pickup_scene == null or is_instance_valid(_current_pickup):
		return

	var instance := pickup_scene.instantiate()
	add_child(instance)
	_current_pickup = instance
	var pickup_node := _find_pickup_node(instance)
	if pickup_node:
		pickup_node.picked_up.connect(_on_pickup_collected, CONNECT_ONE_SHOT)
	else:

		instance.tree_exited.connect(_on_pickup_collected, CONNECT_ONE_SHOT)

func _find_pickup_node(root_node: Node) -> Node:
	if root_node.has_signal("picked_up"):
		return root_node
	for child in root_node.find_children("*", "", true, false):
		if child.has_signal("picked_up"):
			return child
	return null

func _on_pickup_collected() -> void:

	if is_instance_valid(_current_pickup):
		_current_pickup.queue_free()
	_current_pickup = null
	respawn_timer_node.wait_time = respawn_time
	respawn_timer_node.start()

func _on_respawn_timer_timeout() -> void:
	_spawn_pickup()
