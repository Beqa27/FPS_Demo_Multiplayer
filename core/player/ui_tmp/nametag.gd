extends Label3D

# Billboard above remote players showing the username they submitted.
# The local player never sees their own tag.

@onready var player: PlayerController = $".."


func _ready() -> void:
	if player == null:
		return

	player.name_changed.connect(_apply_name)
	_apply_name(player.player_name)


func _apply_name(nametag: String) -> void:
	text = nametag
	visible = not nametag.is_empty() and not player.is_multiplayer_authority()
