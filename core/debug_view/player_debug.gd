extends Camera3D
## Attach to a SEPARATE Camera3D node (not a child of the player).
## Press N to switch between the player camera and this free-fly debug camera.
## Debug controls:
##   Hold Right Mouse  - look around
##   W / S             - fly forward / back (in the direction you look, so looking up = going up)
##   A / D             - strafe left / right
##   Shift             - speed boost
##   Mouse wheel       - change fly speed
##   X                 - toggle "control player": stay in the debug camera,
##                       but the player receives input again (debug cam freezes in place)

@export var player_camera: Camera3D
## Optional: the player node. Its processing is paused while you fly the debug camera.
@export var player: Node
@export var move_speed := 10.0
@export var boost_multiplier := 3.0
@export var mouse_sensitivity := 0.003

var debug_active := false
var controlling_player := false
var _yaw := 0.0
var _pitch := 0.0


func _ready() -> void:
	# Player camera is the main camera at start.
	if player_camera:
		player_camera.make_current()


func _unhandled_input(event: InputEvent) -> void:
	# Toggle debug camera with N
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_N:
		_set_debug(not debug_active)
		return

	if not debug_active:
		return

	# Toggle "control player while in debug cam" with X
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_X:
		_set_control_player(not controlling_player)
		return

	# While controlling the player, the debug camera ignores all input
	if controlling_player:
		return

	# Hold right mouse to look around (like the editor)
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_RIGHT:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if event.pressed else Input.MOUSE_MODE_VISIBLE
			MOUSE_BUTTON_WHEEL_UP:
				move_speed *= 1.2
			MOUSE_BUTTON_WHEEL_DOWN:
				move_speed /= 1.2

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_yaw -= event.relative.x * mouse_sensitivity
		_pitch = clampf(_pitch - event.relative.y * mouse_sensitivity, -PI / 2.0 + 0.01, PI / 2.0 - 0.01)
		rotation = Vector3(_pitch, _yaw, 0.0)


func _process(delta: float) -> void:
	if not debug_active or controlling_player:
		return

	var dir := Vector3.ZERO
	var b := global_transform.basis
	if Input.is_physical_key_pressed(KEY_W): dir -= b.z
	if Input.is_physical_key_pressed(KEY_S): dir += b.z
	if Input.is_physical_key_pressed(KEY_D): dir += b.x
	if Input.is_physical_key_pressed(KEY_A): dir -= b.x

	if dir != Vector3.ZERO:
		var speed := move_speed
		if Input.is_physical_key_pressed(KEY_SHIFT):
			speed *= boost_multiplier
		global_position += dir.normalized() * speed * delta


func _set_debug(on: bool) -> void:
	debug_active = on
	controlling_player = false
	if on:
		# Start from where the player camera is looking
		global_transform = player_camera.global_transform
		_yaw = global_rotation.y
		_pitch = global_rotation.x
		make_current()
		if player:
			player.process_mode = Node.PROCESS_MODE_DISABLED
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		player_camera.make_current()
		if player:
			player.process_mode = Node.PROCESS_MODE_INHERIT
		# Change to MOUSE_MODE_VISIBLE if your player doesn't capture the mouse
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _set_control_player(on: bool) -> void:
	controlling_player = on
	if player:
		player.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	# Change the "on" value to MOUSE_MODE_VISIBLE if your player doesn't capture the mouse
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE
