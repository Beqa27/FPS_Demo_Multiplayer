extends Node

@onready var cam: Camera3D = $"../../../head/Camera3D"
@onready var player: PlayerController = $"../../.."

@export var weapon_decay: float = 4.0 # radians/sec
@export var enable_weapon_kick: bool = true

var weapon_kick_angles: Vector3 = Vector3.ZERO
var _applied_kick: Vector3 = Vector3.ZERO


func _process(delta: float) -> void:
	# remove previous kick
	cam.rotation -= _applied_kick
	_applied_kick = Vector3.ZERO

	if enable_weapon_kick:
		weapon_kick_angles = weapon_kick_angles.move_toward(Vector3.ZERO, delta * weapon_decay)
		cam.rotation += weapon_kick_angles
		_applied_kick = weapon_kick_angles
	else:
		weapon_kick_angles = Vector3.ZERO


# GAME JUICE
func _gun_kick(pitch_deg: float) -> void:
	if not enable_weapon_kick:
		return
	var rad := deg_to_rad(pitch_deg)
	#i think i should NOT stack with += so i will leave as =
	weapon_kick_angles.x = randf_range(-rad, rad)
