extends Node

signal server_started

# ye ye this is just a fallback Teach im not an idiot
const IPADDRESS: String = "localhost"
const PORT := 42069

# Session state for the UI: true while this peer is the host, and the address
# the client asked to join (empty when not joining). Used by the corner HUD.
var is_hosting := false
var join_target := ""
var join_port := PORT

# Human-readable reason for the last failed host/join attempt, shown by the menu.
var last_error := ""


func _ready() -> void:
	multiplayer.connection_failed.connect(_clear_client_session)
	multiplayer.server_disconnected.connect(_clear_client_session)


func start_server() -> Error:
	last_error = ""
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_server(PORT)
	if error != OK:
		last_error = "Could not host on port %d: %s (is another host already running?)" % [PORT, error_string(error)]
		push_error("Could not host: %s" % error_string(error))
		return error
	multiplayer.multiplayer_peer = peer
	is_hosting = true
	join_target = ""
	join_port = PORT
	server_started.emit()
	return OK



func parse_address(input: String) -> Dictionary:
	var target := input.strip_edges()
	var port := PORT

	if target.begins_with("[") and target.contains("]"):
		var close := target.find("]")
		var rest := target.substr(close + 1).strip_edges()
		target = target.substr(1, close - 1)
		if rest.begins_with(":") and rest.substr(1).is_valid_int():
			port = int(rest.substr(1))
	elif target.count(":") == 1:
		var parts := target.split(":", true, 1)
		var port_text := parts[1].strip_edges()
		if port_text.is_valid_int():
			port = int(port_text)
			target = parts[0].strip_edges()
		elif not port_text.is_empty():
			# Not a port number: leave the whole thing as a hostname so the
			# resolve check below reports a clear error.
			pass

	return {"host": target, "port": port}


func start_client(address: String = IPADDRESS) -> Error:
	last_error = ""
	join_target = ""
	var parsed := parse_address(address)
	var target: String = parsed["host"]
	var port: int = parsed["port"]

	if target.is_empty():
		target = IPADDRESS
	# "localhost" can resolve to IPv6 ::1 while the host listens on IPv4.
	if target.to_lower() == "localhost":
		target = "127.0.0.1"

	if port < 1 or port > 65535:
		last_error = "Invalid port %d — use a port between 1 and 65535." % port
		return ERR_INVALID_PARAMETER

	if not target.is_valid_ip_address() and IP.resolve_hostname(target) == "":
		last_error = "Could not find host '%s' — check the IP address." % target
		return ERR_CANT_CREATE

	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_client(target, port)
	if error != OK:
		last_error = "Could not join %s:%d: %s" % [target, port, error_string(error)]
		push_error("Could not join %s:%d: %s" % [target, port, error_string(error)])
		return error
	multiplayer.multiplayer_peer = peer
	is_hosting = false
	join_target = target
	join_port = port
	return OK


func _clear_client_session() -> void:
	join_target = ""


func get_local_ip() -> String:
	for address in IP.get_local_addresses():
		if address.contains(":"):
			continue
		if address.begins_with("127.") or address.begins_with("169.254."):
			continue 
		return address
	return IPADDRESS
