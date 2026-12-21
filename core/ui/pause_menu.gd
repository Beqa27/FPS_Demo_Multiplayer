extends Control

# Esc menu: audio bus volumes and mouse sensitivity. Opens on Esc, pauses the
# game when playing offline, and stays non-pausing during network sessions
# (pausing a listen server would freeze it for the other players).

@onready var _master_slider: HSlider = $Center/Panel/Margin/VBox/AudioMaster/Slider
@onready var _master_value: Label = $Center/Panel/Margin/VBox/AudioMaster/Value
@onready var _music_slider: HSlider = $Center/Panel/Margin/VBox/AudioMusic/Slider
@onready var _music_value: Label = $Center/Panel/Margin/VBox/AudioMusic/Value
@onready var _sfx_slider: HSlider = $Center/Panel/Margin/VBox/AudioSfx/Slider
@onready var _sfx_value: Label = $Center/Panel/Margin/VBox/AudioSfx/Value
@onready var _sensitivity_slider: HSlider = $Center/Panel/Margin/VBox/Sensitivity/Slider
@onready var _sensitivity_value: Label = $Center/Panel/Margin/VBox/Sensitivity/Value
@onready var _resume: Button = $Center/Panel/Margin/VBox/Resume

var _settings: Node


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()

	_settings = get_node_or_null("/root/Settings")
	_master_slider.value = _setting("master_volume", 1.0)
	_music_slider.value = _setting("music_volume", 0.8)
	_sfx_slider.value = _setting("sfx_volume", 1.0)
	_sensitivity_slider.value = _setting("sensitivity_scale", 1.0)

	_master_slider.value_changed.connect(_on_master_changed)
	_music_slider.value_changed.connect(_on_music_changed)
	_sfx_slider.value_changed.connect(_on_sfx_changed)
	_sensitivity_slider.value_changed.connect(_on_sensitivity_changed)
	_resume.pressed.connect(close_menu)

	_update_labels()


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return

	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	if key.keycode != KEY_ESCAPE and key.physical_keycode != KEY_ESCAPE:
		return

	if visible:
		close_menu()
	else:
		open_menu()
	get_viewport().set_input_as_handled()


func open_menu() -> void:
	_update_labels()
	show()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if not _is_networked():
		get_tree().paused = true


func close_menu() -> void:
	hide()
	get_tree().paused = false
	var main_menu := get_parent().get_node_or_null("ui")
	if main_menu == null or not main_menu.visible:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _is_networked() -> bool:
	return not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer)


func _setting(property: String, fallback: float) -> float:
	if _settings == null:
		return fallback
	var value = _settings.get(property)
	return float(value) if value != null else fallback


func _set_setting(method: String, value: float) -> void:
	if _settings != null:
		_settings.call(method, value)


func _on_master_changed(value: float) -> void:
	_set_setting("set_master_volume", value)
	_master_value.text = _percent(value)


func _on_music_changed(value: float) -> void:
	_set_setting("set_music_volume", value)
	_music_value.text = _percent(value)


func _on_sfx_changed(value: float) -> void:
	_set_setting("set_sfx_volume", value)
	_sfx_value.text = _percent(value)


func _on_sensitivity_changed(value: float) -> void:
	_set_setting("set_sensitivity_scale", value)
	_sensitivity_value.text = "%.2fx" % value


func _update_labels() -> void:
	_master_value.text = _percent(_master_slider.value)
	_music_value.text = _percent(_music_slider.value)
	_sfx_value.text = _percent(_sfx_slider.value)
	_sensitivity_value.text = "%.2fx" % _sensitivity_slider.value


func _percent(value: float) -> String:
	return "%d%%" % roundi(value * 100.0)
