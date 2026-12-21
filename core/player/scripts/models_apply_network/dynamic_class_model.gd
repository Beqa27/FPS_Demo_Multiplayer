extends Node3D

## Builds the third-person class model for remote players ("puppets").
##
## Every peer already receives the replicated class_id, so each peer can build
## its own copy locally. Nothing here is network-spawned: no RPCs and no extra
## MultiplayerSpawner entries are needed.
##
## A single model is kept alive per player. PackedScenes are loaded lazily and
## cached, so switching classes only instances the new model and frees the old
## one instead of keeping all classes in memory.

@export_group("Class Models")

## 1 = Scout, 2 = Sniper, 3 = Tank.
@export var class_model_uids: Dictionary = {
	1: "",
	2: "",
	3: "",
}

@export var debug: bool = false

@export_group("Placement")
## Uniform scale applied to every loaded class model. Blockbench/FBX exports
## are usually much smaller than the player (the Scout is ~0.75 units tall,
## while the player is ~2), so raise this until the model matches.
## Can be changed at runtime: `holder.model_scale = 2.5`.
@export_range(0.01, 10.0, 0.01, "or_greater") var model_scale: float = 1.0:
	set(value):
		model_scale = value
		_apply_placement_to_current()
## Offset added to the model's imported transform, in metres. Use the Y
## component to drop a model so its feet sit on the ground.
@export var model_offset: Vector3 = Vector3.ZERO:
	set(value):
		model_offset = value
		_apply_placement_to_current()
## Extra yaw, in degrees, so a model faces the player's forward (-Z) axis.
@export_range(-360.0, 360.0, 1.0, "or_less", "or_greater") var model_yaw_degrees: float = 0.0:
	set(value):
		model_yaw_degrees = value
		_apply_placement_to_current()

@onready var player: PlayerController = $".."

var _current_class_id: int = 0
var _current_model: Node3D = null
var _model_meshes: Array[MeshInstance3D] = []
var _scene_cache: Dictionary = {}
var _warned_missing: Dictionary = {}
## The model's transform exactly as imported. Placement is re-applied from
## this every time, so repeated scale/offset changes never compound.
var _base_model_transform: Transform3D = Transform3D.IDENTITY


func _ready() -> void:
	if player == null:
		push_warning("DynamicClassModel: parent is not a PlayerController.")
		return

	# Later changes come from the replicated class_id on every peer.
	player.class_changed.connect(_on_class_changed)

	# Apply whatever class was already assigned before this node became ready.
	apply_class_model(player.class_id)


func _on_class_changed(class_id: int) -> void:
	apply_class_model(class_id)


## Swaps this puppet to the model for `class_id`. Safe to call repeatedly.
func apply_class_model(class_id: int) -> void:
	if player == null:
		return

	if player.is_local_player():
		_clear_current_model()
		return

	if class_id == _current_class_id and _current_model != null:
		return

	var reference := _get_model_reference(class_id)
	if reference.is_empty():
		_clear_current_model()
		return

	var scene := _load_model_scene(reference)
	if scene == null:
		_clear_current_model()
		return

	_clear_current_model()

	var instance := scene.instantiate()
	if not (instance is Node3D):
		push_error("DynamicClassModel: model root must be a Node3D: %s" % reference)
		instance.queue_free()
		return

	_current_model = instance as Node3D
	_current_class_id = class_id
	add_child(_current_model)
	_base_model_transform = _current_model.transform
	_apply_placement(_current_model)
	_collect_meshes(_current_model)

	if player.has_method("set_class_model_active"):
		player.set_class_model_active(true)

	if debug:
		print("DynamicClassModel: class %d -> %s (%d meshes)" % [class_id, reference, _model_meshes.size()])


## Returns the meshes of the active model so PlayerController can apply the
## damage flash to them.
func get_model_meshes() -> Array[MeshInstance3D]:
	return _model_meshes


## Applies scale/offset/yaw on top of the model's imported transform. It always
## starts from `_base_model_transform`, so it is safe to call repeatedly.
func _apply_placement(model: Node3D) -> void:
	var xform := _base_model_transform
	xform.basis = xform.basis.scaled(Vector3.ONE * model_scale)
	xform.origin = _base_model_transform.origin + model_offset
	model.transform = xform

	if not is_zero_approx(model_yaw_degrees):
		model.rotate_y(deg_to_rad(model_yaw_degrees))


func _apply_placement_to_current() -> void:
	if is_instance_valid(_current_model):
		_apply_placement(_current_model)


func _get_model_reference(class_id: int) -> String:
	if class_id <= 0:
		return ""

	# Accept int keys (normal) and string keys in case the inspector stored them
	# that way after pasting UIDs.
	if class_model_uids.has(class_id):
		return str(class_model_uids[class_id]).strip_edges()

	var text_key := str(class_id)
	if class_model_uids.has(text_key):
		return str(class_model_uids[text_key]).strip_edges()

	return ""


func _clear_current_model() -> void:
	_model_meshes.clear()
	_current_class_id = 0
	_base_model_transform = Transform3D.IDENTITY

	if is_instance_valid(_current_model):
		if _current_model.get_parent() == self:
			remove_child(_current_model)
		_current_model.queue_free()
	_current_model = null

	if player != null and player.has_method("set_class_model_active"):
		player.set_class_model_active(false)


func _load_model_scene(reference: String) -> PackedScene:
	if _scene_cache.has(reference):
		return _scene_cache[reference] as PackedScene

	var resource: Resource = null

	if reference.begins_with("uid://"):
		var uid_id := ResourceUID.text_to_id(reference)
		if uid_id == ResourceUID.INVALID_ID or not ResourceUID.has_id(uid_id):
			_warn_missing_model(reference, "UID not registered (open the editor and let it reimport the asset)")
			return null
		resource = ResourceLoader.load(reference, "PackedScene")
	else:
		resource = load(reference)
		

	if resource is PackedScene:
		_scene_cache[reference] = resource
		return resource as PackedScene

	_warn_missing_model(reference, "not a PackedScene")
	return null


func _warn_missing_model(reference: String, reason: String) -> void:
	# Print once per bad reference so every puppet does not spam the log.
	if _warned_missing.has(reference):
		return
	_warned_missing[reference] = true
	push_warning("DynamicClassModel: %s: %s" % [reason, reference])


func _collect_meshes(node: Node) -> void:
	if node is MeshInstance3D:
		# Dynamic player models live on visual layer 2 so the level occluder
		# bake (layer 1 only) leaves them out of the static occluder mesh.
		node.layers = 2
		if node.mesh != null:
			_model_meshes.append(node)
	for child in node.get_children():
		_collect_meshes(child)
