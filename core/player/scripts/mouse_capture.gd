class_name MouseCaptureComponent extends Node

@export var debug := false
@export_category("Mouse Capture Settings")
@export var initial_mouse_mode : Input.MouseMode = Input.MOUSE_MODE_CAPTURED
@export var mouse_sensitivity : float = 0.005
@export var toggle_action : StringName = &"" # Optional: set an InputMap action name, or leave empty to use Escape

var _mouse_input : Vector2
var _frame_mouse_input : Vector2

@onready var _player: Node = get_parent().get_parent()

func _ready() -> void:
	_apply_settings()
	# Deferred: on clients the multiplayer authority is assigned while the
	# player is being spawned, so wait until the node is fully in the tree.
	_apply_network_role.call_deferred()


func _apply_settings() -> void:
	# Sensitivity is owned by the global Settings autoload so the Esc menu can
	# change it for the current player (and for players spawned later).
	var settings := get_node_or_null("/root/Settings")
	if settings == null:
		return
	var value = settings.get("mouse_sensitivity")
	if value != null:
		mouse_sensitivity = float(value)
	settings.connect("sensitivity_changed", _on_sensitivity_changed)


func _on_sensitivity_changed(value: float) -> void:
	mouse_sensitivity = value

func _apply_network_role() -> void:
	# Remote players must never grab the (single) system mouse.
	if _player is PlayerController and not _player.is_local_player():
		set_process(false)
		set_process_unhandled_input(false)
		return
	set_mouse_captured(initial_mouse_mode == Input.MOUSE_MODE_CAPTURED)

func _unhandled_input(event: InputEvent) -> void:
	if _is_toggle_pressed(event):
		set_mouse_captured(Input.mouse_mode != Input.MOUSE_MODE_CAPTURED)
		get_viewport().set_input_as_handled()
		return

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_mouse_input.x += -event.screen_relative.x * mouse_sensitivity
		_mouse_input.y += -event.screen_relative.y * mouse_sensitivity
		if debug:
			print(_mouse_input)

func _process(_delta: float) -> void:

	_frame_mouse_input = _mouse_input
	_mouse_input = Vector2.ZERO

func get_mouse_input() -> Vector2:
	return _frame_mouse_input

func set_mouse_captured(captured: bool) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if captured else Input.MOUSE_MODE_VISIBLE
	if not captured:
		_mouse_input = Vector2.ZERO
		_frame_mouse_input = Vector2.ZERO

func is_mouse_captured() -> bool:
	return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED

func _is_toggle_pressed(event: InputEvent) -> bool:
	if not toggle_action.is_empty():
		return event.is_action_pressed(toggle_action)
	return event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE
