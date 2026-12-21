extends CharacterBody3D

const DamageFlash = preload("res://core/player/scripts/damage_flash.gd")

@export var health: float = 200.0
@export var debug := true
@export var flash_color: Color = Color(1.0, 0.15, 0.15, 1.0)
@export var flash_duration: float = 0.1
@export var gravity_scale: float = 1.0

var _meshes: Array[MeshInstance3D] = []
var _flash_material: StandardMaterial3D
var _flash_version: int = 0


func _ready() -> void:
	_flash_material = StandardMaterial3D.new()
	_flash_material.emission_enabled = true
	_collect_meshes(self)


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * gravity_scale * delta
	else:
		# Keep a tiny downward snap or zero out vertical velocity when grounded
		if velocity.y < 0.0:
			velocity.y = 0.0

	move_and_slide()


func take_damage(dmg: float) -> void:
	health -= dmg
	if debug:
		print("Enemy health: ", health)

	if health <= 0.0:
		queue_free()
		return

	_flash_red(dmg)


func _flash_red(dmg: float) -> void:
	_flash_version += 1
	var current_version := _flash_version

	_apply_damage_intensity(dmg)

	for mesh in _meshes:
		if is_instance_valid(mesh):
			mesh.material_override = _flash_material

	await get_tree().create_timer(flash_duration).timeout

	if not is_instance_valid(self) or current_version != _flash_version:
		return

	for mesh in _meshes:
		if is_instance_valid(mesh):
			mesh.material_override = null


func _apply_damage_intensity(dmg: float) -> void:
	DamageFlash.apply_to_material(_flash_material, dmg, flash_color)


func _collect_meshes(node: Node) -> void:
	if node is MeshInstance3D:
		_meshes.append(node)
	for child in node.get_children():
		_collect_meshes(child)
