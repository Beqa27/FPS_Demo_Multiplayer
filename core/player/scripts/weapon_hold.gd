
extends Marker3D

@export var player: PlayerController

# Map class/display_name -> UID string (from FileSystem -> Copy UID)
@export var class_weapon_uids: Dictionary = {
	"Sniper": "uid://REPLACE_WITH_SNIPER_UID",
	"Scout": "uid://cm5owfad5dcdi",
	"Tank": "uid://cegwwcvpi61ni",
}

var current_model: Node3D = null

func _ready() -> void:
	if player == null:
		push_warning("WeaponModelLoader: 'player' is not assigned.")
		return

	if not player.is_node_ready():
		await player.ready

	if player.stats != null:
		load_weapon_for_class(player.stats.display_name)
	else:
		push_warning("WeaponModelLoader: 'player.stats' is null.")

	# Follow this player's class, including changes that arrive over the network.
	# (The global SignalBus would affect every player in the scene.)
	player.class_changed.connect(_on_player_class_changed)


func _on_player_class_changed(_class_id: int) -> void:
	# Deferred so PlayerController has fully applied the new stats before we read them.
	call_deferred("_load_current_weapon")


func _load_current_weapon() -> void:
	if player == null or player.stats == null:
		return
	load_weapon_for_class(player.stats.display_name)

func load_weapon_for_class(class_name_key: String) -> void:
	if not class_weapon_uids.has(class_name_key):
		push_warning("No weapon UID configured for class: %s" % class_name_key)
		return

	var uid_text: String = str(class_weapon_uids[class_name_key]).strip_edges()
	if uid_text.is_empty() or uid_text.begins_with("uid://REPLACE_WITH"):
		push_warning("Weapon UID placeholder not set for class: %s" % class_name_key)
		return

	var scene := _load_scene_from_uid(uid_text)
	if scene == null:
		return

	# Remove old model if switching classes at runtime
	if is_instance_valid(current_model):
		current_model.queue_free()
		current_model = null

	var instance := scene.instantiate()
	if instance is Node3D:
		current_model = instance as Node3D
		add_child(current_model)
		_apply_dynamic_layer(current_model)

	else:
		push_error("Weapon scene root must inherit from Node3D: %s" % uid_text)
		instance.queue_free()


## Weapon models are held by a moving player, so keep every mesh on visual
## layer 2 to exclude it from the static occluder bake. First-person weapons
## sit in front of the camera and can overlap a wall occluder, so the level's
## occlusion buffer must never cull them at runtime.
func _apply_dynamic_layer(node: Node) -> void:
	if node is MeshInstance3D:
		node.layers = 2
		node.ignore_occlusion_culling = true
	for child in node.get_children():
		_apply_dynamic_layer(child)

func _load_scene_from_uid(uid_text: String) -> PackedScene:
	var uid_id := ResourceUID.text_to_id(uid_text)
	if uid_id == ResourceUID.INVALID_ID:
		push_error("Invalid UID string: %s" % uid_text)
		return null

	if not ResourceUID.has_id(uid_id):
		push_error("UID not found in project registry: %s" % uid_text)
		return null

	var res := ResourceLoader.load(uid_text, "PackedScene")
	if res is PackedScene:
		return res

	push_error("Loaded resource is not a PackedScene at UID: %s" % uid_text)
	return null
