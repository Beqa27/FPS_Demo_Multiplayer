extends Label

@onready var player: PlayerController = $"../../.."

var _last_max_health: float = -1.0
var _last_current_health: float = -1.0


func _ready() -> void:
	_refresh_label(true)


func _process(_delta: float) -> void:
	_refresh_label(false)


func _refresh_label(force: bool) -> void:
	if player == null or player.stats == null:
		if force or text != "0":
			text = "0"
		_last_max_health = -1.0
		_last_current_health = -1.0
		return

	var max_hp: float = player.stats.max_health
	var cur_hp: float = player.current_health

	if force or not is_equal_approx(max_hp, _last_max_health) or not is_equal_approx(cur_hp, _last_current_health):
		_last_max_health = max_hp
		_last_current_health = cur_hp
		# Pick whichever format you want:
		# text = str(int(ceil(cur_hp)))
		text = "%d / %d" % [int(ceil(cur_hp)), int(ceil(max_hp))]
