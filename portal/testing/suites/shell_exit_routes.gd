extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")

const ROUTE_TICK_LIMIT = 300

var host: Node
var clock: TlcClock
var sound: TlcSoundChannel
var exited = false

func _begin(portal_host: Node) -> void:
	host = portal_host
	clock = host.game_host.clock
	sound = host.game_host.sound
	_module().exit_requested.connect(_on_exit_requested)

func _confirm_quit(quit_script: GDScript, yes_hotspot: Rect2i) -> bool:
	if not _step_until(func(): return _top_is(quit_script)):
		return false
	_module().flow.handle_input(EngineTestSupport.mouse_press(Vector2(yes_hotspot.get_center())))
	_step_until(func(): return exited)
	return exited

func _module() -> TlcShellModule:
	return null

func _on_exit_requested() -> void:
	exited = true

func _go(request: Callable) -> void:
	request.call()
	_step(2)

func _base_is(screen_script: GDScript) -> bool:
	var screen = _module().flow.base_screen()
	return screen != null and screen.get_script() == screen_script

func _top_is(screen_script: GDScript) -> bool:
	var screen = _module().flow.top_screen()
	return screen != null and screen.get_script() == screen_script

func _step(count: int = 1) -> void:
	for ii in count:
		if exited:
			return
		clock.step_ticks(1)
		if not exited:
			sound.notify_playback_finished()

func _step_until(condition: Callable) -> bool:
	for ii in ROUTE_TICK_LIMIT:
		if exited or condition.call():
			return true
		_step()
	return exited or condition.call()
