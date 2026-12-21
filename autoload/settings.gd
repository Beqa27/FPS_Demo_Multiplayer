extends Node

# Global, persistent player settings: audio bus volumes and mouse sensitivity.
# Loaded before the main scene, so any node can read the current values and the
# audio buses are already at the right volume when the game starts.

const CONFIG_PATH: String = "user://settings.cfg"
const BASE_SENSITIVITY: float = 0.005

signal sensitivity_changed(value: float)

var master_volume: float = 1.0
var music_volume: float = 0.8
var sfx_volume: float = 1.0

# Multiplier shown in the menu; the actual mouse capture sensitivity is
# BASE_SENSITIVITY * sensitivity_scale.
var sensitivity_scale: float = 1.0
var mouse_sensitivity: float = BASE_SENSITIVITY


func _ready() -> void:
	Engine.max_fps = 120
	load_settings()


func set_master_volume(value: float) -> void:
	master_volume = clampf(value, 0.0, 1.0)
	_apply_bus("Master", master_volume)
	save_settings()


func set_music_volume(value: float) -> void:
	music_volume = clampf(value, 0.0, 1.0)
	_apply_bus("Music", music_volume)
	save_settings()


func set_sfx_volume(value: float) -> void:
	sfx_volume = clampf(value, 0.0, 1.0)
	_apply_bus("sfx", sfx_volume)
	save_settings()


func set_sensitivity_scale(value: float) -> void:
	sensitivity_scale = clampf(value, 0.05, 10.0)
	mouse_sensitivity = BASE_SENSITIVITY * sensitivity_scale
	sensitivity_changed.emit(mouse_sensitivity)
	save_settings()


func apply_all() -> void:
	_apply_bus("Master", master_volume)
	_apply_bus("Music", music_volume)
	_apply_bus("sfx", sfx_volume)
	mouse_sensitivity = BASE_SENSITIVITY * sensitivity_scale


func _apply_bus(bus_name: String, linear: float) -> void:
	var index := AudioServer.get_bus_index(bus_name)
	if index == -1:
		push_warning("Settings: audio bus '%s' does not exist." % bus_name)
		return

	if linear <= 0.001:
		AudioServer.set_bus_mute(index, true)
		return

	AudioServer.set_bus_mute(index, false)
	AudioServer.set_bus_volume_db(index, linear_to_db(linear))


func load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(CONFIG_PATH) == OK:
		master_volume = config.get_value("audio", "master", master_volume)
		music_volume = config.get_value("audio", "music", music_volume)
		sfx_volume = config.get_value("audio", "sfx", sfx_volume)
		sensitivity_scale = config.get_value("input", "sensitivity", sensitivity_scale)
	apply_all()


func save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("audio", "master", master_volume)
	config.set_value("audio", "music", music_volume)
	config.set_value("audio", "sfx", sfx_volume)
	config.set_value("input", "sensitivity", sensitivity_scale)
	config.save(CONFIG_PATH)
