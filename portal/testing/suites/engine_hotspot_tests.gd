extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")

var _activated: Array = []

func run(runner: Node) -> void:
	_test_overlap_priority(runner)
	_test_disabled(runner)
	_test_actor_bounds(runner)
	_test_key_bindings(runner)
	_test_lock(runner)
	_test_click_buffering(runner)
	_test_input_events(runner)

func _layer() -> TlcHotspotLayer:
	_activated.clear()
	var layer = TlcHotspotLayer.new()
	layer.activated.connect(func(spot_name): _activated.append(spot_name))
	return layer

func _test_overlap_priority(runner: Node) -> void:
	var layer = _layer()
	layer.add_rect("back", Rect2i(0, 0, 100, 100))
	layer.add_rect("front", Rect2i(50, 50, 100, 100))
	layer.click(Vector2(75, 75))
	layer.click(Vector2(10, 10))
	layer.click(Vector2(120, 120))
	var missed = layer.click(Vector2(300, 300))
	runner.assert_true(_activated == ["front", "back", "front"] and not missed, "overlapping spots resolve topmost (last added) first; misses activate nothing")
	runner.assert_true(layer.spot_at(Vector2(99.9, 99.9)) == "front" and layer.spot_at(Vector2(150, 150)) == "", "rects include their left and top edge and exclude their right and bottom edge")

func _test_disabled(runner: Node) -> void:
	var layer = _layer()
	layer.add_rect("back", Rect2i(0, 0, 100, 100))
	layer.add_rect("front", Rect2i(0, 0, 100, 100))
	layer.set_enabled("front", false)
	layer.click(Vector2(10, 10))
	layer.set_enabled("back", false)
	var hit = layer.click(Vector2(10, 10))
	runner.assert_true(_activated == ["back"] and not hit and not layer.is_enabled("front"), "disabled spots are skipped and let clicks through to spots below")

func _test_actor_bounds(runner: Node) -> void:
	var stage = EngineTestSupport.synthetic_stage()
	var actor = EngineTestSupport.synthetic_actor(stage, [[[2, 0, -3], [0, 0, 0], [10, 0, 1], [0, 0, -2]]])
	actor.set_base_position(Vector2i(100, 100))
	var layer = _layer()
	layer.add_rect("floor", Rect2i(0, 0, 512, 384))
	layer.add_actor_bounds("rabbit", actor)
	runner.assert_true(layer.spot_at(Vector2(101, 101)) == "floor", "an actor that is not shown has no bounds")
	actor.play(0)
	stage.step_actors()
	runner.assert_true(layer.spot_at(Vector2(101, 101)) == "rabbit" and layer.spot_at(Vector2(106, 102)) == "rabbit" and layer.spot_at(Vector2(113, 103)) == "rabbit", "actor bounds cover the union of the cels drawn this tick")
	runner.assert_true(layer.spot_at(Vector2(114, 101)) == "floor" and layer.spot_at(Vector2(101, 104)) == "floor", "actor bounds end at the cel edges")
	actor.hide_actor()
	runner.assert_true(layer.spot_at(Vector2(101, 101)) == "floor", "a hidden actor stops catching clicks")
	stage.free()

func _test_key_bindings(runner: Node) -> void:
	var layer = _layer()
	layer.add_rect("go", Rect2i(0, 0, 10, 10))
	layer.bind_key(KEY_ENTER, "go")
	layer.bind_key(KEY_ESCAPE, "quit")
	var bound = layer.press_key(KEY_ENTER)
	var unbound = layer.press_key(KEY_A)
	layer.press_key(KEY_ESCAPE)
	layer.set_enabled("go", false)
	layer.press_key(KEY_ENTER)
	runner.assert_true(bound and not unbound and _activated == ["go", "quit"], "bound keys activate their spot, keys without a spot still activate, disabled spots ignore keys, unbound keys pass through")

func _test_lock(runner: Node) -> void:
	var layer = _layer()
	layer.add_rect("go", Rect2i(0, 0, 10, 10))
	layer.bind_key(KEY_ENTER, "go")
	layer.input_locked = true
	var click_consumed = layer.click(Vector2(5, 5))
	var key_consumed = layer.press_key(KEY_ENTER)
	layer.input_locked = false
	runner.assert_true(click_consumed and key_consumed and _activated.is_empty(), "a locked layer swallows clicks and bound keys without activating")
	layer.click(Vector2(5, 5))
	runner.assert_true(_activated == ["go"], "unlocking restores input")

func _test_click_buffering(runner: Node) -> void:
	var layer = _layer()
	layer.add_rect("first", Rect2i(0, 0, 10, 10))
	layer.add_rect("second", Rect2i(20, 0, 10, 10))
	layer.buffers_click_while_locked = true
	layer.input_locked = true
	layer.click(Vector2(5, 5))
	layer.click(Vector2(25, 5))
	layer.press_key(KEY_ENTER)
	runner.assert_true(_activated.is_empty() and layer.buffered_click() == "first", "a buffering layer keeps only the first click made while locked")
	layer.input_locked = false
	runner.assert_true(_activated == ["first"] and layer.buffered_click() == "", "unlocking delivers the buffered click once")
	layer.input_locked = true
	layer.click(Vector2(5, 5))
	layer.set_enabled("first", false)
	layer.input_locked = false
	runner.assert_true(_activated == ["first"], "a buffered click on a spot disabled before unlock is dropped")

func _test_input_events(runner: Node) -> void:
	var layer = _layer()
	layer.add_rect("go", Rect2i(0, 0, 10, 10))
	layer.bind_key(KEY_SPACE, "go")
	var release = layer.handle_input(EngineTestSupport.mouse_press(Vector2(5, 5), MOUSE_BUTTON_LEFT, false))
	var right = layer.handle_input(EngineTestSupport.mouse_press(Vector2(5, 5), MOUSE_BUTTON_RIGHT))
	var press = layer.handle_input(EngineTestSupport.mouse_press(Vector2(5, 5)))
	var key_event = InputEventKey.new()
	key_event.keycode = KEY_SPACE
	key_event.pressed = true
	var key = layer.handle_input(key_event)
	key_event.echo = true
	var echo = layer.handle_input(key_event)
	runner.assert_true(press and key and not release and not right and not echo and _activated == ["go", "go"], "left press and key press events activate; releases, other buttons, and echoes do not")
