class_name RrfScreen
extends TlcShellScreen

const TICK_MILLISECONDS = 100
const IDLE_MILLISECONDS = 50000
const AMBIENT_MILLISECONDS = 30000
const SCREENS_WITHOUT_OPTIONS = ["opening", "sign_in", "travel", "finale"]

var module: RrfModule = null
var pointer_position: Vector2i:
	get:
		return module.pointer_position
	set(new_position):
		module.pointer_position = new_position
var _timers: Dictionary = {}
var _idle = RrfRepeatingTimer.create(IDLE_MILLISECONDS)

func session() -> RrfSession:
	return module.session

func words() -> RrfWords:
	return module.words()

func pick(site: String, count: int) -> int:
	return module.random_pick.pick(site, count)

func start_repeating(timer_name: String, milliseconds: int, action: Callable) -> void:
	_timers[timer_name] = {"timer": RrfRepeatingTimer.create(milliseconds), "action": action}

func stop_repeating(timer_name: String) -> void:
	_timers.erase(timer_name)

func restart_idle() -> void:
	_idle.restart()

func on_idle() -> void:
	pass

func on_tick() -> void:
	for timer_name in _timers.keys():
		if not _timers.has(timer_name):
			continue
		var entry: Dictionary = _timers[timer_name]
		for ii in entry.timer.advance(TICK_MILLISECONDS):
			if not is_same(_timers.get(timer_name), entry):
				break
			entry.action.call()
	if _idle.advance(TICK_MILLISECONDS) > 0:
		on_idle()

func cursor_at(_point: Vector2i) -> int:
	return RrfAssets.CursorNumber.ARROW

func is_waiting() -> bool:
	return false

func set_cursor(cursor_number: int) -> void:
	module.cursors.set_cursor(str(cursor_number))

func refresh_cursor() -> void:
	set_cursor(cursor_at(pointer_position))

func zone_at(point: Vector2i) -> String:
	var cursor_number = cursor_at(point)
	var zone = super(point)
	if cursor_number != RrfAssets.CursorNumber.ARROW:
		return zone if zone != "" else "cursor_%d" % cursor_number
	return "" if is_waiting() else zone

func on_pointer(event: InputEventMouse) -> bool:
	pointer_position = Vector2i(event.position)
	if event is InputEventMouseButton:
		restart_idle()
	refresh_cursor()
	return false

func on_key_event(event: InputEventKey) -> bool:
	restart_idle()
	if event.ctrl_pressed and event.keycode == KEY_P and accepts_options():
		module.show_screen("options")
		return true
	return false

func can_toggle_options() -> bool:
	return flow.base_screen() == self and not SCREENS_WITHOUT_OPTIONS.has(module.current_screen)

func toggle_options() -> void:
	module.press_options_chord()

func accepts_options() -> bool:
	return false

func resumed_from_overlay() -> void:
	pass

func take_farewell() -> bool:
	return false

func picture_closed() -> void:
	refresh_cursor()

func finish_leaving(_quitting: bool) -> void:
	pass

func plays_hour_on_leaving() -> bool:
	return false
