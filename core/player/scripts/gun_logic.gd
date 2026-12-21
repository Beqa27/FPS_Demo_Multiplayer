extends Node

const BulletTracer := preload("res://core/player/scripts/tracer.gd")

signal ammo_changed(current_bullets: int, max_bullets: int)
signal out_of_ammo
signal update_ammo_ui(current_bullets: int)

@onready var cam: Camera3D = $"../../head/Camera3D"
@onready var player: PlayerController = $"../.."
@onready var firerate: Timer = $firerate
@onready var weapon_hitscan: RayCast3D = $"../../head/Camera3D/weapon_hitscan"
@onready var weapon_hold: Node3D = $"../../head/Camera3D/weapon_hold"

@export var debug: bool = true
@export var enable_weapon_kick: bool = true
@export var weapon_decay: float = 8.0 # how fast the shake fades (higher = shorter shake)
@export var kick_offset_scale: float = 0.01 # camera offset 
@export var max_kick_offset: float = 0.12 # cap so held fire doesn't stack forever

@export_group("Sniper")
@export var sniper_kick_multiplier: float = 1.0 # scales weapon_kick_strength (degrees) for the sniper recoil
@export var sniper_decay: float = 5.0 # how fast the camera settles back down after a shot
@export var max_sniper_recoil_deg: float = 10.0 # cap on stacked upward recoil

@export_category("Gun Sounds")
# AUDIOS: 0 = SMG/Scout, 1 = Tank/Minigun, 2 = Sniper
@export var gun_sounds: Array[AudioStream] = []
@export var sfx_voice_count: int = 6
@onready var sfx_player: AudioStreamPlayer3D = $sfx_guns
var current_gun_sfx_index: int = 0

@export_group("Bullet Tracer")
@export var tracer_enabled: bool = true
@export var tracer_width: float = 0.035
@export var tracer_lifetime: float = 0.08
@export var tracer_color: Color = Color(1.0, 0.85, 0.45, 1.0)

var _sfx_voices: Array[AudioStreamPlayer3D] = []
var _sfx_next: int = 0

var _shake_amount: float = 0.0 
var _shake_time: float = 0.0

var _sniper_recoil: float = 0.0 
var _applied_recoil: float = 0.0 

var current_bullets: int = 0
var max_bullets: int = 0
var can_shoot: bool = false


func _ready() -> void:

	_ensure_sfx_voices()

	firerate.one_shot = true
	refresh_stats()

	if weapon_hitscan != null and player != null:
		weapon_hitscan.add_exception(player)


## Builds the gunshot voice pool once. Also called from the RPC handler in case
## a shot arrives before this node's _ready() has run.
func _ensure_sfx_voices() -> void:
	if not _sfx_voices.is_empty() or sfx_player == null:
		return

	_sfx_voices.append(sfx_player)
	for i in range(maxi(sfx_voice_count - 1, 0)):
		var voice := sfx_player.duplicate() as AudioStreamPlayer3D
		add_child(voice)
		_sfx_voices.append(voice)


func _has_valid_stats() -> bool:
	return player != null and player.stats != null


func refresh_stats() -> void:
	if not _has_valid_stats():
		max_bullets = 0
		current_bullets = 0
		can_shoot = false
		weapon_hitscan.enabled = false
		_emit_ammo_signals()
		if debug:
			push_warning("GunLogic: No class/stats assigned on player; skipping weapon init.")
		return

	firerate.wait_time = maxf(player.stats.fire_rate, 0.01)
	weapon_hitscan.enabled = true
	weapon_hitscan.target_position = Vector3(0.0, 0.0, -player.stats.weapon_range)

	# Manage ammo
	max_bullets = maxi(player.stats.bullet_amount, 0)
	current_bullets = max_bullets
	can_shoot = current_bullets > 0
	_emit_ammo_signals()


func _process(delta: float) -> void:
	# Only the peer that owns this player reads input/shoots.
	if player == null or not player.is_local_player():
		return
	if not _has_valid_stats() or player.is_input_blocked():
		return

	can_shoot = current_bullets > 0

	if _is_sniper():
		if Input.is_action_just_pressed("shoot") and firerate.is_stopped():
			if can_shoot:
				shoot()
			elif debug:
				print("Out of ammo")
	else:
		if Input.is_action_pressed("shoot") and firerate.is_stopped():
			if can_shoot:
				shoot()
			elif debug:
				print("Out of ammo")

	if _is_sniper():
		cam.h_offset = 0.0
		cam.v_offset = 0.0
		_update_sniper_recoil(delta)
	else:
		_update_weapon_shake(delta)


func _is_sniper() -> bool:
	if not _has_valid_stats():
		return false
	return str(player.stats.display_name).to_lower() == "sniper"


func _update_sniper_recoil(delta: float) -> void:
	cam.rotation.x -= _applied_recoil
	_applied_recoil = 0.0

	if not enable_weapon_kick or _sniper_recoil < 0.00001:
		_sniper_recoil = 0.0
		return

	# Positive pitch = look up
	cam.rotation.x += _sniper_recoil
	_applied_recoil = _sniper_recoil

	# Exponential settle (frame-rate independent)
	_sniper_recoil *= exp(-sniper_decay * delta)



func _update_weapon_shake(delta: float) -> void:
	# Clean up any leftover sniper recoil if the class changed
	if _applied_recoil != 0.0:
		cam.rotation.x -= _applied_recoil
		_applied_recoil = 0.0
		_sniper_recoil = 0.0

	if not enable_weapon_kick or _shake_amount < 0.00001 or not _has_valid_stats():
		_shake_amount = 0.0
		cam.h_offset = 0.0
		cam.v_offset = 0.0
		return

	var freq: float = maxf(player.stats.weapon_shot_frequency, 0.0)
	_shake_time += delta
	var t := _shake_time * freq * TAU

	cam.h_offset = sin(t * 0.83 + 1.7) * _shake_amount
	cam.v_offset = sin(t) * _shake_amount

	_shake_amount *= exp(-weapon_decay * delta)


# Called once per bullet fired
func _gun_kick() -> void:
	if not enable_weapon_kick or not _has_valid_stats():
		return

	if _is_sniper():
		var recoil := deg_to_rad(player.stats.weapon_kick_strength) * sniper_kick_multiplier
		_sniper_recoil = minf(_sniper_recoil + recoil, deg_to_rad(max_sniper_recoil_deg))
	else:
		var strength: float = player.stats.weapon_kick_strength * kick_offset_scale
		_shake_amount = minf(_shake_amount + strength, max_kick_offset)
		_shake_time = 0.0 # restart the wave so every shot starts with a punch


func _get_gun_sfx_index() -> int:
	if not _has_valid_stats():
		return clampi(current_gun_sfx_index, 0, maxi(gun_sounds.size() - 1, 0))

	var class_name_lower := str(player.stats.display_name).to_lower()
	match class_name_lower:
		"scout", "smg":
			return 0
		"tank", "minigun":
			return 1
		"sniper":
			return 2
		_:
			return clampi(current_gun_sfx_index, 0, maxi(gun_sounds.size() - 1, 0))


# Plays one shot on every peer. Audio is an event, not replicated state, so it
# goes through an RPC instead of the MultiplayerSynchronizer. call_local makes
# the shooter hear it too, so there is no separate local-only path.
# Only this player's authority (the shooter) may trigger it, and losing an
# occasional shot on a bad connection is fine, hence unreliable_ordered.
@rpc("authority", "call_local", "unreliable_ordered")
func play_gunshot(sfx_index: int, pitch: float) -> void:
	_ensure_sfx_voices()
	if gun_sounds.is_empty() or _sfx_voices.is_empty():
		return

	var idx := clampi(sfx_index, 0, gun_sounds.size() - 1)
	if gun_sounds[idx] == null:
		return

	var voice := _sfx_voices[_sfx_next]
	_sfx_next = (_sfx_next + 1) % _sfx_voices.size()

	voice.stream = gun_sounds[idx]
	voice.pitch_scale = pitch
	voice.play()


func _play_gun_sfx() -> void:
	if gun_sounds.is_empty():
		return
	var idx := clampi(_get_gun_sfx_index(), 0, gun_sounds.size() - 1)
	if gun_sounds[idx] == null:
		return

	# Every peer plays the shot from this player's replicated position, so
	# remote players hear it in 3D from the correct distance and direction.
	var pitch := randf_range(0.95, 1.05)
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		# Single-player / editor testing: no peers to send to.
		play_gunshot(idx, pitch)
	else:
		play_gunshot.rpc(idx, pitch)


## Draws this shot's tracer on every peer. Only the shooting player's
## authority may call it, and it receives the exact world-space start/end the
## shooter computed from its spread raycast, so remote peers render the real
## trajectory without re-simulating anything.
@rpc("authority", "call_local", "unreliable_ordered")
func play_tracer(from: Vector3, to: Vector3) -> void:
	if not tracer_enabled:
		return
	var scene := get_tree().current_scene
	if scene == null:
		return
	var tracer = BulletTracer.new()
	scene.add_child(tracer)
	tracer.setup(from, to, tracer_width, tracer_lifetime, tracer_color)


## Barrel tip of the currently loaded weapon model, falling back to the hold
## point if the model has no "Muzzle" marker (or has not loaded yet).
func _get_muzzle_position() -> Vector3:
	var model: Node = weapon_hold.get("current_model")
	if is_instance_valid(model):
		var muzzle := model.get_node_or_null("Muzzle") as Node3D
		if muzzle != null:
			return muzzle.global_position
	return weapon_hold.global_position


func _broadcast_tracer() -> void:
	if not tracer_enabled:
		return


	var to := weapon_hitscan.to_global(weapon_hitscan.target_position)
	if weapon_hitscan.is_colliding():
		to = weapon_hitscan.get_collision_point()

	var from := _get_muzzle_position()
	var cam_forward := -cam.global_transform.basis.z
	if (to - cam.global_position).dot(cam_forward) < (from - cam.global_position).dot(cam_forward):
		from = cam.global_position + cam_forward * 0.05

	if from.distance_squared_to(to) < 0.01:
		return

	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		play_tracer(from, to)
	else:
		play_tracer.rpc(from, to)


func shoot() -> void:
	if not _has_valid_stats() or player.is_input_blocked():
		return

	if current_bullets <= 0:
		can_shoot = false
		out_of_ammo.emit()
		return

	firerate.wait_time = maxf(player.stats.fire_rate, 0.01)
	firerate.start()
	current_bullets = maxi(current_bullets - 1, 0)
	can_shoot = current_bullets > 0
	_emit_ammo_signals()

	_gun_kick()
	_play_gun_sfx()

	if debug:
		print("shooting | bullets left: ", current_bullets)

	# Apply angular spread right before forcing the raycast update
	_apply_spread(player.stats.weapon_range, player.stats.weapon_spray)
	weapon_hitscan.force_raycast_update()

	# Same spread-adjusted raycast as the damage check below, so the tracer
	# follows the spray (including on a miss).
	_broadcast_tracer()

	if current_bullets <= 0:
		out_of_ammo.emit()

	if not weapon_hitscan.is_colliding():
		return

	var body := weapon_hitscan.get_collider()
	if body is PlayerController:
		# Player hits are validated by the server and applied on the victim's
		# authority; players' health is never changed by the shooter directly.
		player.request_player_hit(body.get_path(), player.stats.weapon_damage)
	elif body and body.has_method("take_damage"):
		body.take_damage(player.stats.weapon_damage)
	elif body and body.get_parent() and body.get_parent().has_method("take_damage"):
		body.get_parent().take_damage(player.stats.weapon_damage)


func add_ammo(amount: int) -> void:
	if not _has_valid_stats() or amount <= 0:
		return
	current_bullets = mini(current_bullets + amount, max_bullets)
	can_shoot = current_bullets > 0
	_emit_ammo_signals()


func _emit_ammo_signals() -> void:
	ammo_changed.emit(current_bullets, max_bullets)
	update_ammo_ui.emit(current_bullets)


func _apply_spread(range_distance: float, max_spread_degrees: float) -> void:
	var base_dir := Vector3(0.0, 0.0, -range_distance)
	if max_spread_degrees <= 0.0:
		weapon_hitscan.target_position = base_dir
		return

	var max_rad := deg_to_rad(max_spread_degrees)

	var yaw := randf_range(-max_rad, max_rad)
	var pitch := randf_range(-max_rad, max_rad)

	var dir := Vector3.FORWARD.rotated(Vector3.UP, yaw).rotated(Vector3.RIGHT, pitch)
	weapon_hitscan.target_position = dir.normalized() * range_distance
