extends MultiplayerSpawner

@export var net_player: PackedScene

@export var local_placeholder: Node


func _ready() -> void:
	MultiplayerManager.server_started.connect(_on_server_started)
	multiplayer.peer_connected.connect(spawn_player)
	multiplayer.peer_disconnected.connect(remove_player)
	multiplayer.connected_to_server.connect(_on_session_started)


func _on_server_started() -> void:
	_on_session_started()

	spawn_player(1)


func _on_session_started() -> void:
	if is_instance_valid(local_placeholder):
		local_placeholder.queue_free()


func spawn_player(id: int) -> void:
	if not multiplayer.is_server():
		return

	var root := get_node_or_null(spawn_path)
	if root == null:
		push_error("MultiplayerSpawner: invalid spawn_path %s" % spawn_path)
		return
	# Guard against spawning the same peer twice.
	if root.has_node(str(id)):
		return

	var player: Node = net_player.instantiate()
	player.name = str(id)


	player.set_multiplayer_authority(id)

	root.call_deferred("add_child", player)


func remove_player(id: int) -> void:
	if not multiplayer.is_server():
		return

	var root := get_node_or_null(spawn_path)
	if root == null:
		return

	var player := root.get_node_or_null(str(id))
	if player:
		player.queue_free()
