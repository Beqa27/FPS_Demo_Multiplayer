class_name PlayerController
extends CharacterBody3D

signal died
signal respawned

signal class_changed(class_id: int)
signal damaged(amount: float)
signal name_changed(nametag: String)

const ItemPickup := preload("res://core/Item_pickups/base/item_pickup.gd")
const DamageFlash = preload("res://core/player/scripts/damage_flash.gd")

@export var debug: bool = false

@export_category("Respawn")
## Optional Marker3D spawn points. One is picked at random on respawn.
## Leave empty for now: the player will reuse its original spawn transform.
@export var player_respawners: Array[Marker3D] = []

@export_category("Damage Flash")
## Colour used when this player is hit by another player. Attackers see the
## victim's body flash with this colour, using the adversary's damage scaling.
@export var flash_color: Color = Color(1.0, 0.15, 0.15, 1.0)
@export var flash_duration: float = 0.1

var current_health: float = 1.0

var is_dead: bool = false:
	set(value):
		if is_dead == value:
			return
		is_dead = value

		if not is_node_ready():
			return

		if value:
			# Stop being hit by rays/areas while dead. collision_mask stays
			# intact so the body still collides with the world.
			collision_layer = 0
			velocity = Vector3.ZERO
			_movement_velocity = Vector3.ZERO
		else:
			collision_layer = _default_collision_layer

		# Remote puppets use their mesh as the visible body; hide it while dead.
		if not is_local_player():
			_refresh_body_mesh_visibility()
			if _weapon_hold != null:
				_weapon_hold.visible = not value
			if _dynamic_class_model != null:
				_dynamic_class_model.visible = not value

var _console_open: bool = false
var _spawn_transform: Transform3D
var _default_collision_layer: int

var _flash_material: StandardMaterial3D
var _flash_version: int = 0
var _class_model_active: bool = false

# STATS PRELOADED
const SCOUT_STATS = preload("uid://cftxx24pfe0te")
const SNIPER_STATS = preload("uid://hshn262wnb1j")
const TANK_STATS = preload("uid://bfsqqw3t1vwxj")

## class_id -> stats resource. This is the single source of truth for what a
## class means, both locally and when the id is replicated from the authority.
const CLASS_STATS: Dictionary = {
	1: SCOUT_STATS,
	2: SNIPER_STATS,
	3: TANK_STATS,
}

@export_category("References")
@export var camera_controller: CameraController
@export var mouse_capture: MouseCaptureComponent
@export var stats: CharacterStats
@onready var gun_logic: Node = $Components/GunLogic

# Nodes that only make sense on the peer that owns this player.
@onready var _camera: Camera3D = $head/Camera3D
@onready var _ears: AudioListener3D = $Components/ears/player_ears
@onready var _crosshair: Control = $Components/UI_crosshair
@onready var _cards: Control = $Components/Cards
@onready var _name_entry: Control = $Components/NameEntry
@onready var _respawn_ui: Control = $Components/Respawn_ui
@onready var _dash: Node = $Components/dash
@onready var _body_mesh: MeshInstance3D = $MeshInstance3D
@onready var _dynamic_class_model: Node3D = $Dynamic_class_model
@onready var _weapon_hold: Node3D = $head/Camera3D/weapon_hold
@onready var _damage_vignette: Control = $Components/DamageVignette

## Network-replicated class selection (1 = Scout, 2 = Sniper, 3 = Tank, 0 = none).
## The MultiplayerSynchronizer in player.tscn syncs this from the player's
## multiplayer authority to every other peer.
@export var class_id: int = 0:
	set(value):
		if class_id == value:
			return
		class_id = value

		if is_node_ready():
			_apply_class()

## Network-replicated username. Filled in by the name prompt (SignalBus.set_name)
## and synced to every peer so remote copies can label their 3D billboard.
@export var player_name: String = "":
	set(value):
		var cleaned := value.strip_edges()
		if player_name == cleaned:
			return
		player_name = cleaned
		name_changed.emit(player_name)

# UNOPTIMIZED CODE INCOMING
@onready var sfx_ammo_pick: AudioStreamPlayer3D = $Components/PickUpSFX/SFX_Ammo_Pick
@onready var sfx_health: AudioStreamPlayer3D = $Components/PickUpSFX/SFX_Health

var _input_dir: Vector2
var _movement_velocity: Vector3 = Vector3.ZERO

## Group used by the scene to mark valid player start positions.
const SPAWN_GROUP := &"player_spawn"


func _enter_tree() -> void:
	# Remember the authored layer before death/respawn ever flips it. This has
	# to happen before any replicated is_dead state can be applied.
	_default_collision_layer = collision_layer

	if name.is_valid_int():
		var peer_id := int(name)
		if peer_id > 0:
			set_multiplayer_authority(peer_id)


func _ready() -> void:
	_flash_material = StandardMaterial3D.new()
	_flash_material.emission_enabled = true


	if name.is_valid_int() and (is_local_player() or multiplayer.is_server()):
		_apply_spawn_point(int(name))

	_spawn_transform = global_transform

	# class_id wins over the editor-assigned stats resource when it is set,
	# because it is the property that gets replicated to remote peers.
	if class_id > 0:
		_apply_class()
	elif stats != null:
		current_health = stats.max_health
	elif debug:
		push_warning("PlayerController: Spawned with no class/stats assigned.")

	SignalBus.take_damage.connect(_on_take_damage)
	SignalBus.change_class.connect(_on_class_changed)
	SignalBus.set_name.connect(_on_set_name)

	# Signals instead of polling Console.is_visible() every frame.
	Console.console_opened.connect(_on_console_opened)
	Console.console_closed.connect(_on_console_closed)
	_console_open = Console.is_visible()

	# Authority is already assigned by the spawner before the node enters the
	# tree, but defer anyway so every child (camera, UI, mouse capture) is ready.
	_setup_network_role.call_deferred()

	if debug:
		print("Spawned with %s health | authority: %s" % [current_health, get_multiplayer_authority()])



func is_local_player() -> bool:
	if not is_inside_tree():
		return true
	return is_multiplayer_authority()


func _apply_spawn_point(peer_id: int) -> void:
	var markers := get_tree().get_nodes_in_group(SPAWN_GROUP)
	if markers.is_empty():
		return
	var marker := markers[(peer_id - 1) % markers.size()] as Node3D
	if marker != null:
		global_transform = marker.global_transform

func _setup_network_role() -> void:
	if not is_inside_tree():
		return

	if is_local_player():
		_body_mesh.visible = false
		if _dynamic_class_model != null:
			_dynamic_class_model.visible = false
		if is_dead:
			collision_layer = 0
		if _camera != null:
			_camera.make_current()
		if _ears != null:
			_ears.make_current()
		return

	# Movement comes from the synchronizer, so run no local physics.
	set_physics_process(false)
	_input_dir = Vector2.ZERO

	if _camera != null:
		_camera.current = false
	if _ears != null:
		_ears.current = false
	if _crosshair != null:
		_crosshair.visible = false
		_crosshair.set_process(false)
	if _cards != null:
		_cards.visible = false
		_cards.set_process(false)
	if _name_entry != null:
		_name_entry.visible = false
		_name_entry.set_process(false)
	if _respawn_ui != null:
		_respawn_ui.visible = false
	if _damage_vignette != null:
		_damage_vignette.visible = false
		_damage_vignette.set_process(false)
	if mouse_capture != null:
		mouse_capture.set_process(false)
		mouse_capture.set_process_unhandled_input(false)
	if gun_logic != null:
		gun_logic.set_process(false)
	if _dash != null:
		_dash.set_process(false)
		_dash.set_physics_process(false)

	# Placeholder body so remote players are visible until a real player model
	# is attached. The synchronizer keeps this node's transform up to date.
	_refresh_body_mesh_visibility()
	if _weapon_hold != null:
		_weapon_hold.visible = not is_dead
	if _dynamic_class_model != null:
		_dynamic_class_model.visible = not is_dead
	if is_dead:
		collision_layer = 0


## Called by Dynamic_class_model when a puppet body model is shown or cleared.
## Hides the placeholder capsule while a real class model is active.
func set_class_model_active(active: bool) -> void:
	if _class_model_active == active:
		return
	_class_model_active = active
	_refresh_body_mesh_visibility()


func _refresh_body_mesh_visibility() -> void:
	if _body_mesh == null:
		return

	if is_local_player():
		_body_mesh.visible = false
	else:
		_body_mesh.visible = not is_dead and not _class_model_active



func is_input_blocked() -> bool:
	# Any UI that frees the cursor (Esc menu, class picker, main menu) must also
	# block gameplay input, otherwise clicking a slider or button fires the
	# weapon and moves the player.
	return is_dead or _console_open or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED


func _on_console_opened() -> void:
	_console_open = true
	_stop_horizontal_movement()


func _on_console_closed() -> void:
	_console_open = false


func _stop_horizontal_movement() -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	_movement_velocity.x = 0.0
	_movement_velocity.z = 0.0
	_input_dir = Vector2.ZERO


func _input(event: InputEvent) -> void:
	if not is_local_player():
		return
	if stats == null or is_input_blocked():
		return

	if event.is_action_pressed("jump") and is_on_floor() and stats.jump_velocity > 0.0:
		velocity.y = stats.jump_velocity


func _physics_process(delta: float) -> void:
	# Remote puppets are moved by the MultiplayerSynchronizer.
	if not is_local_player():
		return

	if not is_on_floor():
		velocity += delta * get_gravity()

	if camera_controller != null and mouse_capture != null and not is_input_blocked():
		camera_controller.update_camera_rotation(mouse_capture._mouse_input)

	# Freeze horizontal movement and death checks until a class/stats resource is assigned
	if stats == null or is_dead:
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return

	if current_health <= 0.0:
		Die()
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return

	# Console or any cursor-free UI is open: freeze the player but keep
	# gravity/world collision.
	if is_input_blocked():
		_stop_horizontal_movement()
		move_and_slide()
		return

	_input_dir = Input.get_vector("left", "right", "forward", "back")
	var current_velocity := Vector2(_movement_velocity.x, _movement_velocity.z)

	# Air control scales how quickly you can change velocity, not the target speed.
	var control: float = 1.0 if is_on_floor() else stats.air_control
	var direction := transform.basis * Vector3(_input_dir.x, 0.0, _input_dir.y).normalized()

	if direction:
		var target := Vector2(direction.x, direction.z) * stats.speed
		current_velocity = current_velocity.lerp(target, stats.acceleration * control)
	elif is_on_floor():
		current_velocity = current_velocity.move_toward(Vector2.ZERO, stats.decceleration)

	_movement_velocity = Vector3(current_velocity.x, velocity.y, current_velocity.y)
	velocity = _movement_velocity

	move_and_slide()


func update_rotation(rotation_input: Vector3) -> void:
	global_transform.basis = Basis.from_euler(rotation_input)


func Die() -> void:
	if is_dead:
		return

	is_dead = true
	current_health = 0.0
	velocity = Vector3.ZERO
	_movement_velocity = Vector3.ZERO

	if mouse_capture != null:
		mouse_capture.set_mouse_captured(false)

	died.emit()

	if debug:
		print("Died")


## Entry point for the death UI / console. On a networked client this asks the
## server for permission; the server (or offline play) respawns immediately.
func respawn() -> void:
	if not is_dead:
		return
	if not is_multiplayer_authority():
		return

	if multiplayer.is_server():
		_do_respawn()
	else:
		request_respawn.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func request_respawn() -> void:
	if not multiplayer.is_server():
		return
	if multiplayer.get_remote_sender_id() != get_multiplayer_authority():
		return

	var owner_id := get_multiplayer_authority()
	if owner_id == 1:
		_do_respawn()
	else:
		perform_respawn.rpc_id(owner_id)


@rpc("any_peer", "call_remote", "reliable")
func perform_respawn() -> void:
	var sender := multiplayer.get_remote_sender_id()
	if sender != 0 and sender != 1:
		return
	if not is_multiplayer_authority():
		return

	_do_respawn()


func _do_respawn() -> void:
	var respawn_transform := _get_respawn_transform()
	global_transform = respawn_transform
	reset_physics_interpolation()
	velocity = Vector3.ZERO
	_movement_velocity = Vector3.ZERO

	is_dead = false
	current_health = stats.max_health if stats != null else 1.0

	if gun_logic != null and gun_logic.has_method("refresh_stats"):
		gun_logic.refresh_stats()

	if mouse_capture != null:
		mouse_capture.set_mouse_captured(true)

	respawned.emit()

	if debug:
		print("Respawned at %s" % respawn_transform.origin)

func request_player_hit(target_path: NodePath, amount: float) -> void:
	if not is_local_player() or is_dead:
		return

	if multiplayer.is_server():
		_server_handle_hit(multiplayer.get_unique_id(), target_path, amount)
	else:
		request_hit.rpc_id(1, target_path, amount)


@rpc("any_peer", "call_remote", "reliable")
func request_hit(target_path: NodePath, amount: float) -> void:
	if not multiplayer.is_server():
		return

	var sender := multiplayer.get_remote_sender_id()
	if sender != get_multiplayer_authority():
		return

	_server_handle_hit(sender, target_path, amount)


## Server-side validation: the shooter must own the reporting node and the
## target must be a living player. The hit is then relayed to the victim's
## authority, which is the only peer allowed to change its health.
func _server_handle_hit(shooter_id: int, target_path: NodePath, amount: float) -> void:
	if not multiplayer.is_server():
		return
	if shooter_id != get_multiplayer_authority():
		return

	var target := get_node_or_null(target_path)
	if target == self or not (target is PlayerController):
		return

	var victim := target as PlayerController
	if victim.is_dead:
		return

	var damage := clampf(amount, 0.0, 1000.0)
	# Prefer server-side stats when the shooter's class is known; this stops a
	# client from inventing an arbitrary damage value.
	if stats != null:
		damage = clampf(stats.weapon_damage, 0.0, 1000.0)

	var victim_id := victim.get_multiplayer_authority()
	if victim_id == 1:
		victim.apply_damage(damage, shooter_id)
	else:
		victim.receive_damage.rpc_id(victim_id, damage, shooter_id)

	# Show the hit on every peer (notably the shooter) using the same flash
	# the adversary uses. call_local also flashes on the server.
	if multiplayer.has_multiplayer_peer():
		victim.flash_damage.rpc(damage)
	else:
		victim.flash_damage(damage)


@rpc("any_peer", "call_remote", "reliable")
func receive_damage(amount: float, shooter_id: int) -> void:
	if not is_multiplayer_authority():
		return
	if multiplayer.get_remote_sender_id() != 1:
		return

	apply_damage(amount, shooter_id)


func apply_damage(amount: float, _shooter_id: int = 0) -> void:
	if not is_local_player() or is_dead or amount <= 0.0:
		return

	current_health -= amount
	if debug:
		print("New health: %s" % current_health)

	damaged.emit(amount)

	if current_health <= 0.0:
		Die()


## Called on every peer by the server when this player is hit by another
## player. Uses the same damage-scaled flash as the adversary.
@rpc("any_peer", "call_local", "reliable")
func flash_damage(amount: float) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if sender != 0 and sender != 1:
		return
	_flash_red(amount)


func _flash_red(dmg: float) -> void:
	if _flash_material == null:
		return

	var meshes := _get_damage_flash_meshes()
	if meshes.is_empty():
		return

	_flash_version += 1
	var current_version := _flash_version

	DamageFlash.apply_to_material(_flash_material, dmg, flash_color)

	for mesh in meshes:
		if is_instance_valid(mesh):
			mesh.material_override = _flash_material

	await get_tree().create_timer(flash_duration).timeout

	if not is_instance_valid(self) or current_version != _flash_version:
		return

	for mesh in meshes:
		if is_instance_valid(mesh):
			mesh.material_override = null


## Meshes that should flash when this player is hit: the placeholder capsule
## (visible until a model loads) plus the active class model's meshes.
func _get_damage_flash_meshes() -> Array[MeshInstance3D]:
	var meshes: Array[MeshInstance3D] = []

	if _body_mesh != null:
		meshes.append(_body_mesh)

	if _dynamic_class_model != null and _dynamic_class_model.has_method("get_model_meshes"):
		meshes.append_array(_dynamic_class_model.get_model_meshes())

	return meshes


func _on_take_damage(amount: float) -> void:
	apply_damage(amount)


## SignalBus listener: only the peer that owns this player may set its name.
func _on_set_name(nametag: String) -> void:
	if not is_local_player():
		return
	player_name = nametag


func _get_respawn_transform() -> Transform3D:
	# Keep only markers that still exist and are in the scene tree.
	var valid_markers: Array[Marker3D] = []
	for marker in player_respawners:
		if marker != null and is_instance_valid(marker) and marker.is_inside_tree():
			valid_markers.append(marker)

	# Network players are instantiated from player.tscn, so they do not carry
	# the per-instance respawners that a hand-placed player node can have.
	# Fall back to the same group used for initial spawn points so every peer
	# still respawns on a valid map marker.
	if valid_markers.is_empty():
		for node in get_tree().get_nodes_in_group(SPAWN_GROUP):
			if node is Marker3D and node.is_inside_tree():
				valid_markers.append(node)

	if not valid_markers.is_empty():
		var chosen: Marker3D = valid_markers.pick_random()
		return chosen.global_transform

	if not player_respawners.is_empty():
		push_warning("PlayerController: no valid player_respawners, using the original spawn position.")

	# No respawners assigned yet: reuse where this player started.
	return _spawn_transform


func _on_class_changed(new_class_id: int) -> void:

	if not is_local_player():
		return

	if not CLASS_STATS.has(new_class_id):
		if debug:
			push_warning("Unknown class_id: %s" % new_class_id)
		return

	if class_id == new_class_id:
		# Re-selecting the current class still refreshes stats/health.
		_apply_class()
	else:
		# The setter applies the class and emits class_changed.
		class_id = new_class_id


func _apply_class() -> void:
	var new_stats: CharacterStats = CLASS_STATS.get(class_id)
	if new_stats == null:
		return

	stats = new_stats
	if not is_dead:
		current_health = stats.max_health

	if gun_logic != null and gun_logic.has_method("refresh_stats"):
		gun_logic.refresh_stats()

	class_changed.emit(class_id)

	if debug:
		print("Applied class %d | %s | health: %s" % [class_id, stats.display_name, current_health])


func _pick_buff(bufftype: int, buff_amount: int) -> bool:
	if stats == null or is_dead or buff_amount <= 0:
		return false

	match bufftype:
		ItemPickup.BUFF.AMMO:
			if gun_logic == null:
				return false
			var before: int = gun_logic.get("current_bullets")
			gun_logic.call("add_ammo", buff_amount)

			if gun_logic.get("current_bullets") == before:
				return false

			if sfx_ammo_pick != null:
				sfx_ammo_pick.play()

		ItemPickup.BUFF.HEALTH:
			if current_health >= stats.max_health:
				return false
			current_health = minf(current_health + buff_amount, stats.max_health)

			if sfx_health != null:
				sfx_health.play()

		ItemPickup.BUFF.SHIELD:
			# Still contemplating on adding Shield
			return false

	if debug:
		print("Picked up buff %s (+%s) | health: %s / %s" % [bufftype, buff_amount, current_health, stats.max_health])
	return true
