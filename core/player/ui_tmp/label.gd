extends Label

@onready var gun_logic: Node = $"../../GunLogic"


func _ready() -> void:
	gun_logic.update_ammo_ui.connect(_on_ui_update)
	_on_ui_update(gun_logic.current_bullets)


func _on_ui_update(bullets: int) -> void:
	text = str(bullets)
