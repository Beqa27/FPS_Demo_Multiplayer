extends Control

# Class selection cards shown when the player spawns without a class.
# While the panel is open the mouse stays visible so the buttons are clickable;
# picking a class (or setting one any other way, e.g. the console) hides it again.

@onready var player: PlayerController = $"../.."
@onready var button_scout: Button = $button_scout
@onready var button_sniper: Button = $button_sniper
@onready var button_tank: Button = $button_tank


func _ready() -> void:
	button_scout.pressed.connect(_select_class.bind(1))
	button_sniper.pressed.connect(_select_class.bind(2))
	button_tank.pressed.connect(_select_class.bind(3))

	# Any class change hides the panel, including the console `change_class` command.
	SignalBus.change_class.connect(_on_class_changed)

	if player != null:
		player.name_changed.connect(_on_name_changed)

	# A player that already has stats (set in a scene or by the console) skips the picker.
	# Otherwise the class picker waits until the name prompt has been submitted.
	if player != null and player.stats != null:
		_hide_panel()
	elif _has_name():
		_show_panel()
	else:
		_hide_panel()


func _process(_delta: float) -> void:
	# Keep the cursor free while the picker is open (Escape toggles capture otherwise).
	if visible and Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _select_class(class_id: int) -> void:
	# PlayerController listens to this signal and applies the matching stats.
	SignalBus.change_class.emit(class_id)


func _on_class_changed(_class_id: int) -> void:
	_hide_panel()


func _has_name() -> bool:
	return player != null and not player.player_name.is_empty()


func _on_name_changed(_nametag: String) -> void:
	# Remote puppets never open their own class picker.
	if player == null or not player.is_local_player():
		return
	if player.stats != null:
		return
	if _has_name():
		_show_panel()


func _show_panel() -> void:
	visible = true
	_set_mouse_captured(false)


func _hide_panel() -> void:
	visible = false
	_set_mouse_captured(true)


func _set_mouse_captured(captured: bool) -> void:
	if player != null and player.mouse_capture != null:
		player.mouse_capture.set_mouse_captured(captured)
		return

	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if captured else Input.MOUSE_MODE_VISIBLE
