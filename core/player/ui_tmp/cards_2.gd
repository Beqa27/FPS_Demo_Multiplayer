extends Control


@onready var player: PlayerController = $"../.."
@onready var button_respawn: Button = $button_respawn


func _ready() -> void:
	visible = false

	if button_respawn != null:
		button_respawn.pressed.connect(_on_button_respawn_pressed)

	if player != null:
		player.died.connect(_on_player_died)
		player.respawned.connect(_on_player_respawned)


func _process(_delta: float) -> void:
	# Keep the cursor free while the panel is open, even if mouse capture toggles.
	if visible and Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _on_player_died() -> void:
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	if button_respawn != null:
		button_respawn.grab_focus()


func _on_player_respawned() -> void:
	visible = false


func _on_button_respawn_pressed() -> void:
	if player != null:
		player.respawn()
