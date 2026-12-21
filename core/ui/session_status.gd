extends Control

# Small corner HUD that shows the session address once the player hosts or
# joins, so the full-screen menu can get out of the way immediately.

@onready var _label: Label = $Label

var _connected := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	MultiplayerManager.server_started.connect(_refresh)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_disconnected)
	multiplayer.server_disconnected.connect(_on_disconnected)
	_refresh()


func _on_connected() -> void:
	_connected = true
	_refresh()


func _on_disconnected() -> void:
	_connected = false
	_refresh()


func _refresh() -> void:
	var text := ""

	if MultiplayerManager.is_hosting:
		text = "HOSTING  %s:%d" % [MultiplayerManager.get_local_ip(), MultiplayerManager.PORT]
	elif not MultiplayerManager.join_target.is_empty():
		var verb := "JOINED" if _connected else "CONNECTING TO"
		text = "%s  %s:%d" % [verb, MultiplayerManager.join_target, MultiplayerManager.join_port]

	_label.text = text
	visible = not text.is_empty()
