extends Control

# Username prompt for the local player. It appears as soon as the session
# starts (right after hosting/joining) and the class picker waits until a name
# has been submitted. The name is sent through SignalBus as a plain String;
# PlayerController stores it and the replicated 3D billboard picks it up.

@onready var player: PlayerController = $"../.."
@onready var _name_input: LineEdit = $Center/VBoxContainer/NameInput
@onready var _confirm: Button = $Center/VBoxContainer/Confirm


func _ready() -> void:
	visible = false

	if player == null:
		return

	_confirm.pressed.connect(_submit)
	_name_input.text_submitted.connect(_on_name_submitted)
	player.name_changed.connect(_on_name_changed)

	# Only the peer that owns this player writes their own name.
	if not player.is_local_player():
		return

	if player.player_name.is_empty():
		_show_prompt()
	else:
		hide()


func _process(_delta: float) -> void:
	# The game captures the mouse; the prompt needs it back to be clickable.
	if visible and Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _on_name_submitted(_text: String) -> void:
	_submit()


func _submit() -> void:
	var nametag := _name_input.text.strip_edges()
	if nametag.is_empty():
		_name_input.grab_focus()
		return

	# PlayerController listens to this and replicates the name to every peer.
	SignalBus.set_name.emit(nametag)
	hide()


func _on_name_changed(nametag: String) -> void:
	if not nametag.is_empty():
		hide()


func _show_prompt() -> void:
	show()
	_name_input.grab_focus.call_deferred()
