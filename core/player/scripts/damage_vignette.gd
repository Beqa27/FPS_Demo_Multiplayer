extends Control

## Full-screen red edge vignette shown on the local player's screen when they
## take damage from another player. The flash strength follows the same
## damage thresholds as the adversary's hit flash.

const DamageFlash = preload("res://core/player/scripts/damage_flash.gd")

@export var fade_duration: float = 0.4

@onready var _player: PlayerController = $"../.."
@onready var _rect: ColorRect = $Vignette

var _material: ShaderMaterial
var _tween: Tween
var _intensity: float = 0.0


func _ready() -> void:
	# Never eat mouse input from the game.
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_material = _rect.material as ShaderMaterial
	_apply_intensity(0.0)

	# Only the peer that owns this player may render the damage vignette.
	# Remote puppets share the same UI nodes, so hide it on them.
	if _player == null or not _player.is_local_player():
		visible = false
		set_process(false)
		return

	_player.damaged.connect(_on_player_damaged)


func _on_player_damaged(amount: float) -> void:
	if _material == null:
		return

	# Stack with whatever is already fading out so rapid hits stay visible.
	var strength := maxf(_intensity, DamageFlash.vignette_strength(amount))
	_apply_intensity(strength)

	if _tween != null and _tween.is_valid():
		_tween.kill()

	_tween = create_tween()
	_tween.tween_method(_apply_intensity, strength, 0.0, fade_duration)


func _apply_intensity(value: float) -> void:
	_intensity = value
	if _material != null:
		_material.set_shader_parameter("intensity", value)
