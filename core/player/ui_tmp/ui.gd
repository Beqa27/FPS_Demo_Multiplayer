extends Control

# Startup menu: host, join by IP, or play offline. It is instanced under a
# CanvasLayer in the map scene, so it is always visible until the player picks
# an option. The session address is shown by the corner HUD, so this menu gets
# out of the way as soon as host/join succeeds instead of hanging around.

@onready var _address: LineEdit = $Center/VBoxContainer/Address
@onready var _status: Label = $Center/VBoxContainer/Status


func _ready() -> void:
	# Keep working even if the game tree is paused.
	process_mode = Node.PROCESS_MODE_ALWAYS

	MultiplayerManager.server_started.connect(_on_server_started)
	multiplayer.connected_to_server.connect(_on_session_started)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)

	_set_status("")


func _process(_delta: float) -> void:
	# The game captures the mouse; the menu needs it back to be clickable.
	if visible and Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _on_create_pressed() -> void:
	var error := MultiplayerManager.start_server()
	if error != OK:
		_set_status(MultiplayerManager.last_error if not MultiplayerManager.last_error.is_empty() else "Could not host: %s" % error_string(error))
		return

	# The corner HUD shows the address; proceed straight into the game.
	print("Hosting on port %d | LAN IP: %s" % [MultiplayerManager.PORT, MultiplayerManager.get_local_ip()])
	_proceed()


func _on_join_pressed() -> void:
	var target := _address.text.strip_edges()
	if target.is_empty():
		target = MultiplayerManager.IPADDRESS

	var error := MultiplayerManager.start_client(target)
	if error != OK:
		_set_status(MultiplayerManager.last_error if not MultiplayerManager.last_error.is_empty() else "Could not join %s: %s" % [target, error_string(error)])
		return

	_proceed()


func _proceed() -> void:
	hide()
	_set_status("")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_server_started() -> void:
	hide()


func _on_session_started() -> void:
	hide()


func _on_connection_failed() -> void:
	show()
	_set_status("Could not connect — check the host IP and try again.")


func _on_server_disconnected() -> void:
	show()
	_set_status("Disconnected from the server.")


func _set_status(text: String) -> void:
	if _status != null:
		_status.text = text
