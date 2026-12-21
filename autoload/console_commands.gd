extends Node

var _pressed_keys := {}


func _ready() -> void:
	# Arguments the console passes in are ALWAYS strings (the input line gets split),
	# so convert to float inside the command function.
	Console.add_command("damage", console_take_damage, ["amount"], 1, "Deal damage to the player.")
	Console.add_command("keys", console_keys, 0, 0, "Print which keys the game currently sees as pressed.")
	Console.add_command("set_class", console_change_class, ["class_id"], 0, "Change Class")
	Console.add_command("host", console_host, 0, 0, "Host a listen server.")
	Console.add_command("join", console_join, ["ip"], 0, "Join a host by IP (default localhost).")
	Console.add_command("check_layers", console_check_layers, 0, 0, "Check dynamic visuals use layer 2 and occluders skip layer 2.")
func console_take_damage(amount) -> void:
	var dmg := float(amount)
	SignalBus.take_damage.emit(dmg)
	Console.print_line("Dealt %s points of damage" % dmg)

func console_keys() -> void:
	Console.print_line("Pressed: %s" % str(_pressed_keys.keys()))


func console_host() -> void:
	var err := MultiplayerManager.start_server()
	if err == OK:
		Console.print_line("Hosting on port %d | LAN IP: %s" % [MultiplayerManager.PORT, MultiplayerManager.get_local_ip()])
	else:
		Console.print_line("Could not host: %s" % error_string(err))


func console_join(ip_arg = "") -> void:
	var target := str(ip_arg).strip_edges()
	if target.is_empty():
		target = MultiplayerManager.IPADDRESS

	var err := MultiplayerManager.start_client(target)
	if err == OK:
		Console.print_line("Joining %s:%d" % [target, MultiplayerManager.PORT])
	else:
		Console.print_line("Could not join %s: %s" % [target, error_string(err)])
# Console arguments arrive as Strings, so the parameter must stay untyped/String.
# A typed `int` parameter makes callv() silently fail to call this function.
func console_change_class(class_id_arg) -> void:
	if not str(class_id_arg).is_valid_int():
		Console.print_line("Invalid class id (use 1-scout, 2-sniper, 3-tank)")
		return

	var class_id := int(class_id_arg)
	match class_id:
		1, 2, 3:
			SignalBus.change_class.emit(class_id)
			Console.print_line("Changed class to %s" % ["scout", "sniper", "tank"][class_id - 1])
		_:
			Console.print_line("Invalid class id (use 1-scout, 2-sniper, 3-tank)")


## Scans the live scene for dynamically instantiated visuals (everything outside
## the static Arena node) and reports anything that is not on visual layer 2.
func console_check_layers() -> void:
	var scene := get_tree().current_scene
	if scene == null:
		Console.print_line("No current scene.")
		return

	var checked := 0
	var wrong: Array[String] = []
	for child in scene.get_children():
		if child.name == "Arena":
			continue
		var nodes: Array[Node] = []
		if child is GeometryInstance3D:
			nodes.append(child)
		nodes.append_array(child.find_children("*", "GeometryInstance3D", true, false))
		for node in nodes:
			if not (node is GeometryInstance3D):
				continue
			checked += 1
			var visual := node as GeometryInstance3D
			if visual.layers != 2:
				wrong.append("%s (layers=%d)" % [str(scene.get_path_to(visual)), visual.layers])

	var occluders := scene.find_children("*", "OccluderInstance3D", true, false)
	var bad_occluders: Array[String] = []
	for node in occluders:
		var occluder := node as OccluderInstance3D
		if (occluder.bake_mask & 2) != 0:
			bad_occluders.append(str(scene.get_path_to(occluder)))

	if wrong.is_empty():
		Console.print_line("Dynamic visuals: %d checked, all on layer 2." % checked)
	else:
		Console.print_line("Dynamic visuals: %d checked, %d NOT on layer 2:" % [checked, wrong.size()])
		for entry in wrong:
			Console.print_line("  " + entry)

	if occluders.is_empty():
		Console.print_line("Occluders: none in current scene.")
	elif bad_occluders.is_empty():
		Console.print_line("Occluders: %d found, layer 2 excluded from bake mask." % occluders.size())
	else:
		Console.print_line("Occluders: layer 2 is STILL enabled in bake mask for:")
		for entry in bad_occluders:
			Console.print_line("  " + entry)


func _input(event : InputEvent) -> void:
	if event is InputEventKey:
		if event.pressed:
			_pressed_keys[event.physical_keycode] = true
		else:
			_pressed_keys.erase(event.physical_keycode)
