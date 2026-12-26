extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")

const WALK_POINT = Vector2(20, 20)
const JUMP_POINT = Vector2(80, 20)
const OUTSIDE = Vector2(150, 90)

class HeldScreen extends TlcScreen:
	var events: Array = []
	var binds = true

	func enter() -> void:
		if not binds:
			return
		held_controls.pressed.connect(func(control_name): events.append("down " + control_name))
		held_controls.released.connect(func(control_name): events.append("up " + control_name))
		held_controls.add("walk", [KEY_LEFT, KEY_A], Rect2i(10, 10, 30, 30))
		held_controls.add("jump", [KEY_SPACE], Rect2i(70, 10, 30, 30))

	func on_key(keycode: Key) -> void:
		events.append("key " + OS.get_keycode_string(keycode))

	func on_key_released(keycode: Key) -> void:
		events.append("released " + OS.get_keycode_string(keycode))

	func on_pointer(_event: InputEventMouse) -> bool:
		events.append("pointer")
		return false

var _flow: TlcScreenFlow
var _screen: HeldScreen

func run(runner: Node) -> void:
	for test_name in [
		"_test_keys", "_test_two_keys", "_test_two_fingers", "_test_slide", "_test_emulated_mouse",
		"_test_mouse", "_test_overlay", "_test_leaving", "_test_pause_and_focus", "_test_key_down_before_open",
		"_test_no_controls",
	]:
		var clock = TlcClock.new()
		var stage = EngineTestSupport.synthetic_stage()
		var channel = TlcSoundChannel.new()
		stage.sound_channel = channel
		stage.attach_clock(clock)
		_flow = TlcScreenFlow.create(stage, clock)
		runner.add_child(clock)
		runner.add_child(channel)
		runner.add_child(stage)
		stage.add_child(_flow)
		_screen = HeldScreen.new()
		_flow.goto(_screen)
		call(test_name, runner, clock)
		_flow.close_all()
		for part in [stage, clock, channel]:
			runner.remove_child(part)
			part.free()

func _key(keycode: Key, pressed: bool, echo: bool = false) -> void:
	var event = InputEventKey.new()
	event.keycode = keycode
	event.pressed = pressed
	event.echo = echo
	_flow.handle_input(event)

func _touch(index: int, pressed: bool, point: Vector2) -> bool:
	var event = InputEventScreenTouch.new()
	event.index = index
	event.pressed = pressed
	event.position = point
	return _flow.handle_input(event)

func _drag(index: int, point: Vector2) -> void:
	var event = InputEventScreenDrag.new()
	event.index = index
	event.position = point
	_flow.handle_input(event)

func _click(pressed: bool, point: Vector2, device: int = 0) -> bool:
	var event = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = point
	event.device = device
	return _flow.handle_input(event)

func _move(point: Vector2) -> void:
	var event = InputEventMouseMotion.new()
	event.position = point
	_flow.handle_input(event)

func _changes() -> Array:
	return _screen.events.filter(func(entry): return entry.begins_with("down ") or entry.begins_with("up "))

func _test_keys(runner: Node, _clock: TlcClock) -> void:
	_key(KEY_LEFT, true)
	_key(KEY_LEFT, true, true)
	runner.assert_true(_screen.held_controls.is_held("walk") and _changes() == ["down walk"], "key down and echo press once")
	_key(KEY_LEFT, false)
	runner.assert_true(not _screen.held_controls.is_held("walk") and _screen.events == ["down walk", "key Left", "up walk", "released Left"], "key up releases and reaches the screen")

func _test_two_keys(runner: Node, _clock: TlcClock) -> void:
	_key(KEY_LEFT, true)
	_key(KEY_A, true)
	_key(KEY_LEFT, false)
	runner.assert_true(_screen.held_controls.is_held("walk") and _changes() == ["down walk"], "a control stays held while a second key is down")
	_key(KEY_A, false)
	runner.assert_true(_changes() == ["down walk", "up walk"], "the last key up releases")

func _test_two_fingers(runner: Node, _clock: TlcClock) -> void:
	runner.assert_true(_touch(0, true, WALK_POINT) and _touch(1, true, JUMP_POINT), "touches on controls are taken")
	runner.assert_true(_screen.held_controls.is_held("walk") and _screen.held_controls.is_held("jump"), "two fingers hold two controls")
	_touch(0, false, WALK_POINT)
	runner.assert_true(not _screen.held_controls.is_held("walk") and _screen.held_controls.is_held("jump"), "each finger releases its own")
	_touch(1, false, JUMP_POINT)
	runner.assert_true(_changes() == ["down walk", "down jump", "up walk", "up jump"], "one signal per change")

func _test_slide(runner: Node, _clock: TlcClock) -> void:
	_touch(0, true, WALK_POINT)
	_drag(0, OUTSIDE)
	runner.assert_true(not _screen.held_controls.is_held("walk"), "a finger that slides off releases")
	_drag(0, JUMP_POINT)
	runner.assert_true(_screen.held_controls.is_held("jump"), "a finger that slides on holds")
	_touch(0, false, JUMP_POINT)
	runner.assert_true(_changes() == ["down walk", "up walk", "down jump", "up jump"], "sliding signals each change")

func _test_emulated_mouse(runner: Node, _clock: TlcClock) -> void:
	runner.assert_true(_click(true, WALK_POINT, InputEvent.DEVICE_ID_EMULATION), "an emulated press on a control is taken")
	_touch(0, true, WALK_POINT)
	_touch(0, false, WALK_POINT)
	runner.assert_true(not _screen.held_controls.is_held("walk") and _changes() == ["down walk", "up walk"], "an emulated mouse press is not counted as a second holder")
	runner.assert_true(_click(false, OUTSIDE, InputEvent.DEVICE_ID_EMULATION) and not _screen.events.has("pointer"), "the emulated release of a control press never reaches the screen")
	_click(true, OUTSIDE, InputEvent.DEVICE_ID_EMULATION)
	runner.assert_true(_screen.events.has("pointer"), "a press elsewhere reaches the screen")

func _test_mouse(runner: Node, _clock: TlcClock) -> void:
	_click(true, WALK_POINT)
	runner.assert_true(_screen.held_controls.is_held("walk"), "the mouse holds a control")
	_move(OUTSIDE)
	runner.assert_true(not _screen.held_controls.is_held("walk"), "the mouse sliding off releases")
	_move(WALK_POINT)
	_click(false, WALK_POINT)
	runner.assert_true(_changes() == ["down walk", "up walk", "down walk", "up walk"] and not _screen.events.has("pointer"), "mouse up releases")

func _test_overlay(runner: Node, _clock: TlcClock) -> void:
	_key(KEY_LEFT, true)
	_touch(0, true, JUMP_POINT)
	_flow.push_overlay(TlcScreen.new())
	runner.assert_true(_changes() == ["down walk", "down jump", "up walk", "up jump"], "an overlay releases everything")
	_key(KEY_LEFT, false)
	_flow.pop_overlay()
	_drag(0, JUMP_POINT)
	runner.assert_true(not _screen.held_controls.is_held("walk") and not _screen.held_controls.is_held("jump"), "nothing is held after the overlay closes")

func _test_leaving(runner: Node, _clock: TlcClock) -> void:
	var events = _screen.events
	_key(KEY_LEFT, true)
	_flow.goto(TlcScreen.new())
	runner.assert_true(events.back() == "up walk", "leaving the screen releases")

func _test_pause_and_focus(runner: Node, clock: TlcClock) -> void:
	_key(KEY_LEFT, true)
	clock.pause()
	runner.assert_true(not _screen.held_controls.is_held("walk"), "pause releases")
	clock.resume()
	for notification_kind in [Node.NOTIFICATION_APPLICATION_PAUSED, Node.NOTIFICATION_APPLICATION_FOCUS_OUT, Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		_key(KEY_LEFT, true, true)
		runner.assert_true(_screen.held_controls.is_held("walk"), "a repeat holds again")
		_flow.notification(notification_kind)
		runner.assert_true(not _screen.held_controls.is_held("walk"), "losing the application releases")

func _test_key_down_before_open(runner: Node, _clock: TlcClock) -> void:
	_key(KEY_LEFT, true)
	_screen = HeldScreen.new()
	_flow.goto(_screen)
	runner.assert_true(not _screen.held_controls.is_held("walk"), "a key already down does not count")
	_key(KEY_LEFT, true, true)
	runner.assert_true(_screen.held_controls.is_held("walk") and _screen.events == ["down walk"], "it counts once it repeats")

func _test_no_controls(runner: Node, _clock: TlcClock) -> void:
	_screen = HeldScreen.new()
	_screen.binds = false
	_flow.goto(_screen)
	_key(KEY_LEFT, true)
	_key(KEY_LEFT, true, true)
	_click(true, WALK_POINT)
	runner.assert_true(_screen.events == ["key Left", "pointer"], "a screen without controls gets presses as before")
	runner.assert_true(not _touch(0, true, WALK_POINT), "a touch is not taken without controls")
