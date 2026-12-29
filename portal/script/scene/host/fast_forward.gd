extends Node

const HOLD_KEY = KEY_F10
const SPEED_SETTING = "portal/fast_forward/speed"
const NORMAL_SPEED = 1.0
const FASTEST_SPEED = 16.0
const MASTER_BUS = 0

var game_host: TlcGameHost = null
var is_active = false

static func configured_speed() -> float:
	return clampf(float(ProjectSettings.get_setting(SPEED_SETTING, NORMAL_SPEED)), NORMAL_SPEED, FASTEST_SPEED)

func _input(event: InputEvent) -> void:
	var key_event = event as InputEventKey
	if key_event == null or key_event.echo:
		return
	if key_event.keycode != HOLD_KEY and key_event.physical_keycode != HOLD_KEY:
		return
	if not key_event.pressed:
		stop()
	else:
		start()

func _process(_delta: float) -> void:
	if is_active and game_host.movie_player != null:
		game_host.movie_player.skip()

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_EXIT_TREE]:
		stop()

func start() -> void:
	if game_host.clock.is_paused():
		return
	is_active = true
	_apply_speed(configured_speed())

func stop() -> void:
	if not is_active:
		return
	is_active = false
	_apply_speed(NORMAL_SPEED)

func _apply_speed(speed: float) -> void:
	Engine.time_scale = speed
	AudioServer.playback_speed_scale = speed
	AudioServer.set_bus_mute(MASTER_BUS, is_active)
