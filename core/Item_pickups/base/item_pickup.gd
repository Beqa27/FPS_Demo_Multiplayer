extends Node3D

signal picked_up

@onready var Area: Area3D = $Area3D

enum BUFF {
	AMMO,
	HEALTH,
	SHIELD
}

@export var bufftype: BUFF
@export var buff_amount: int = 25

func _ready() -> void:
	if Area and not Area.body_entered.is_connected(_on_area_3d_body_entered):
		Area.body_entered.connect(_on_area_3d_body_entered)

func _on_area_3d_body_entered(body: Node3D) -> void:
	if not body.has_method("_pick_buff"):
		return

	if not body._pick_buff(bufftype, buff_amount):
		return
	

	picked_up.emit()
	queue_free()
