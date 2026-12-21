extends Node

@export var player : PlayerController
@export var debug : bool = true
@export var dash_speed : float = 24.0
@export var dash_duration : float = 0.18
@export var dash_cooldown : float = 0.8
@onready var sfx_dash: AudioStreamPlayer3D = $sfx_dash
@onready var sfx_dash_refil: AudioStreamPlayer3D = $sfx_dash_refil

# children
@onready var cooldown : Timer = $cooldown
@onready var duraiton : Timer = $duraiton
# end children

var can_dash : bool = false
var _is_dashing : bool = false
var _dash_direction : Vector3 = Vector3.ZERO


func _ready() -> void:
	duraiton.one_shot = true
	cooldown.one_shot = true

	duraiton.timeout.connect(_on_duration_timeout)
	cooldown.timeout.connect(_on_cooldown_timeout)


func _process(_delta: float) -> void:
	if player == null or not player.is_local_player():
		can_dash = false
		return

	# 1. Check class eligibility from the stats resource
	can_dash = (
		player != null
		and player.stats != null
		and not player.is_input_blocked()
		and player.stats.display_name == "Scout"
	)

	# 2. Trigger dash only when eligible, not already dashing, and cooldown is finished
	if can_dash and not _is_dashing and cooldown.is_stopped() and Input.is_action_just_pressed("dash"):
		_start_dash()


func _physics_process(_delta: float) -> void:
	if player == null or not player.is_local_player():
		return
	if not _is_dashing or player.is_input_blocked():
		return

	# Override horizontal velocity during the dash window while preserving vertical velocity
	player.velocity.x = _dash_direction.x * dash_speed
	player.velocity.z = _dash_direction.z * dash_speed
	player._movement_velocity = player.velocity
	player.move_and_slide()


func _start_dash() -> void:
	_dash_direction = _get_dash_direction()
	_is_dashing = true

	# Start active dash window and begin cooldown timer
	duraiton.wait_time = dash_duration
	duraiton.start()

	cooldown.wait_time = dash_cooldown
	cooldown.start()
	sfx_dash.play()
	if debug:
		print("Dashed in direction: ", _dash_direction)


func _get_dash_direction() -> Vector3:
	# If movement keys are pressed, project input onto horizontal basis
	if player._input_dir.length_squared() > 0.001:
		var input_vec := Vector3(player._input_dir.x, 0.0, player._input_dir.y).normalized()
		var world_dir := player.global_transform.basis * input_vec
		world_dir.y = 0.0
		return world_dir.normalized()

	# dash along the horizontal direction the camera is facing
	var cam_forward := -player.camera_controller.global_transform.basis.z
	cam_forward.y = 0.0
	if cam_forward.length_squared() > 0.001:
		return cam_forward.normalized()

	return -player.global_transform.basis.z.normalized()


func _on_duration_timeout() -> void:
	_is_dashing = false
	
	if debug:
		print("Dash ended")


func _on_cooldown_timeout() -> void:
	sfx_dash_refil.play()
	if debug:
		print("Dash cooldown ready")
