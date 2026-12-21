extends Node

@onready var spawn_1: Marker3D = $spawn1
@onready var spawn_2: Marker3D = $spawn2
@onready var sapwn_3: Marker3D = $sapwn3
@onready var respawn_timr: Timer = $respawn_timr

@export var adversary: PackedScene
@export var respawn_delay: float = 3.0

var _spawn_points: Array[Marker3D] = []
var _active_by_point: Dictionary = {} 
var _pending_respawns: Array[Marker3D] = []


func _ready() -> void:
	_spawn_points = [spawn_1, spawn_2, sapwn_3]

	if respawn_timr != null:
		respawn_timr.one_shot = true
		respawn_timr.wait_time = respawn_delay
		if not respawn_timr.timeout.is_connected(_on_respawn_timer_timeout):
			respawn_timr.timeout.connect(_on_respawn_timer_timeout)

	for point in _spawn_points:
		if point != null:
			_spawn_at(point)


func _spawn_at(point: Marker3D) -> void:
	if adversary == null or point == null:
		return
	if _active_by_point.has(point) and is_instance_valid(_active_by_point[point]):
		return

	var instance := adversary.instantiate()
	add_child(instance)

	if instance is Node3D:
		(instance as Node3D).global_transform = point.global_transform
	elif instance.has_method("set_global_position"):
		instance.set_global_position(point.global_position)

	_active_by_point[point] = instance
	_connect_death_signals(instance, point)


func _connect_death_signals(enemy: Node, point: Marker3D) -> void:
	# Support either a custom "died" signal or freeing/removing the node
	if enemy.has_signal("died"):
		enemy.died.connect(_on_adversary_died.bind(enemy, point), CONNECT_ONE_SHOT)
	enemy.tree_exited.connect(_on_adversary_exited.bind(enemy, point), CONNECT_ONE_SHOT)


func _on_adversary_died(enemy: Node, point: Marker3D) -> void:
	_queue_respawn(point)
	if is_instance_valid(enemy):
		enemy.queue_free()


func _on_adversary_exited(enemy: Node, point: Marker3D) -> void:
	# Avoid double-queuing if _on_adversary_died already queued this point
	if _active_by_point.get(point) == enemy:
		_active_by_point.erase(point)
		_queue_respawn(point)


func _queue_respawn(point: Marker3D) -> void:
	if point == null:
		return
	_active_by_point.erase(point)

	if not _pending_respawns.has(point):
		_pending_respawns.append(point)

	if respawn_timr != null and respawn_timr.is_stopped():
		respawn_timr.wait_time = respawn_delay
		respawn_timr.start()


func _on_respawn_timer_timeout() -> void:
	while not _pending_respawns.is_empty():
		var point: Marker3D = _pending_respawns.pop_front()
		if is_instance_valid(point):
			_spawn_at(point)
