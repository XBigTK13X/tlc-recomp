extends Node

const DEFAULT_SETTINGS_PATH = "user://portal/settings.cfg"
const SCALING_MODE_FIT = "fit"
const SCALING_MODE_INTEGER = "integer"
const SCALING_MODES = [SCALING_MODE_FIT, SCALING_MODE_INTEGER]
const PICTURE_SMOOTHING_OFF = "off"
const PICTURE_SMOOTHING_SOFT_PIXELS = "soft_pixels"
const PICTURE_SMOOTHING_SMOOTH_EDGES = "smooth_edges"
const PICTURE_SMOOTHING_MODES = [PICTURE_SMOOTHING_OFF, PICTURE_SMOOTHING_SOFT_PIXELS, PICTURE_SMOOTHING_SMOOTH_EDGES]

const DEFAULTS = {
	"display": {
		"fullscreen": false,
		"scaling_mode": SCALING_MODE_FIT,
		"picture_smoothing": PICTURE_SMOOTHING_OFF,
	},
	"audio": {
		"master_volume_percent": 100,
	},
	"launcher": {
		"last_game_id": "",
	},
}

var settings_path = DEFAULT_SETTINGS_PATH
var _config = ConfigFile.new()

func load_from_disk(path: String = DEFAULT_SETTINGS_PATH) -> void:
	settings_path = path
	_config = ConfigFile.new()
	var load_result = _config.load(settings_path)
	if load_result != OK and load_result != ERR_FILE_NOT_FOUND:
		Portal.Log.warn("Settings file unreadable (" + error_string(load_result) + "), using defaults")
		_config = ConfigFile.new()
	for section in DEFAULTS.keys():
		for key in DEFAULTS[section].keys():
			if not _config.has_section_key(section, key):
				_config.set_value(section, key, DEFAULTS[section][key])
	save_to_disk()
	apply()

func save_to_disk() -> void:
	DirAccess.make_dir_recursive_absolute(settings_path.get_base_dir())
	var save_result = _config.save(settings_path)
	if save_result != OK:
		Portal.Log.error("Could not save settings to " + settings_path + ": " + error_string(save_result))

func apply() -> void:
	var bus_volume = clampf(float(master_volume_percent()) / 100.0, 0.0, 1.0)
	AudioServer.set_bus_volume_db(0, linear_to_db(bus_volume))
	if DisplayServer.get_name() == "headless" or OS.has_feature("mobile"):
		return
	if fullscreen():
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)

func fullscreen() -> bool:
	return bool(_config.get_value("display", "fullscreen", DEFAULTS.display.fullscreen))

func scaling_mode() -> String:
	var mode = str(_config.get_value("display", "scaling_mode", DEFAULTS.display.scaling_mode))
	if not SCALING_MODES.has(mode):
		return SCALING_MODE_FIT
	return mode

func picture_smoothing() -> String:
	var mode = str(_config.get_value("display", "picture_smoothing", DEFAULTS.display.picture_smoothing))
	if not PICTURE_SMOOTHING_MODES.has(mode):
		return PICTURE_SMOOTHING_OFF
	return mode

func master_volume_percent() -> int:
	return clampi(int(_config.get_value("audio", "master_volume_percent", DEFAULTS.audio.master_volume_percent)), 0, 100)

func last_game_id() -> String:
	return str(_config.get_value("launcher", "last_game_id", DEFAULTS.launcher.last_game_id))

func set_fullscreen(enabled: bool) -> void:
	_change("display", "fullscreen", enabled)

func set_scaling_mode(mode: String) -> void:
	if not SCALING_MODES.has(mode):
		Portal.Log.warn("Ignoring unknown scaling mode " + mode)
		return
	_change("display", "scaling_mode", mode)

func set_picture_smoothing(mode: String) -> void:
	if not PICTURE_SMOOTHING_MODES.has(mode):
		Portal.Log.warn("Ignoring unknown picture smoothing " + mode)
		return
	_change("display", "picture_smoothing", mode)

func set_master_volume_percent(percent: int) -> void:
	_change("audio", "master_volume_percent", clampi(percent, 0, 100))

func set_last_game_id(game_id: String) -> void:
	_change("launcher", "last_game_id", game_id)

func _change(section: String, key: String, value: Variant) -> void:
	_config.set_value(section, key, value)
	save_to_disk()
	apply()
