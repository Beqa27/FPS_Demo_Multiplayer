class_name CharacterStats extends Resource

@export var display_name : String = "Unnamed"
@export var speed : float = 5.0
@export var acceleration : float = 0.3
@export var decceleration : float = 3.0
@export var max_health : float = 100.0

@export_group("Jump")
## How fast the player launches upward (0 = can't jump)
@export var jump_velocity : float = 5.0
## How much steering you keep while airborne (0 = none, 1 = full)
@export_range(0.0, 1.0) var air_control : float = 0.3


@export_category("weaapon stats")
@export var weapon_spray : float
@export var weapon_range : float
@export var fire_rate : float
@export var weapon_damage : float
@export var bullet_amount : int
@export var weapon_kick_strength : float
@export var weapon_shot_frequency : float
