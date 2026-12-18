extends RefCounted

func run(runner: Node) -> void:
	_test_predicate(runner)
	_test_buttons(runner)
	_test_press_release(runner)
	_test_hover(runner)
	_test_disabled_and_locked(runner)
	_test_defaults(runner)

func _button(button_index: MouseButton, pressed: bool, point: Vector2) -> InputEventMouseButton:
	var event = InputEventMouseButton.new()
	event.button_index = button_index
	event.pressed = pressed
	event.position = point
	return event

func _motion(point: Vector2) -> InputEventMouseMotion:
	var event = InputEventMouseMotion.new()
	event.position = point
	return event

func _record(layer: TlcHotspotLayer) -> Array:
	var log: Array = []
	layer.activated.connect(func(spot_name): log.append("down " + spot_name))
	layer.released.connect(func(spot_name): log.append("up " + spot_name))
	layer.entered.connect(func(spot_name): log.append("enter " + spot_name))
	layer.left.connect(func(spot_name): log.append("leave " + spot_name))
	return log

func _test_predicate(runner: Node) -> void:
	var layer = TlcHotspotLayer.new()
	var log = _record(layer)
	var allowed = [false]
	layer.add_predicate("shape", Rect2i(10, 10, 20, 20), func(point: Vector2i): return allowed[0])
	runner.assert_true(not layer.handle_input(_button(MOUSE_BUTTON_LEFT, true, Vector2(15, 15))) and log.is_empty(), "predicate false inside the rectangle misses")
	allowed[0] = true
	runner.assert_true(layer.handle_input(_button(MOUSE_BUTTON_LEFT, true, Vector2(15, 15))) and log == ["down shape"], "predicate true inside the rectangle hits")
	log.clear()
	runner.assert_true(not layer.handle_input(_button(MOUSE_BUTTON_LEFT, true, Vector2(40, 40))) and log.is_empty(), "predicate true outside the rectangle misses")
	var seen = []
	layer.remove("shape")
	layer.add_predicate("probe", Rect2i(0, 0, 5, 5), func(point: Vector2i): seen.append(point); return true)
	layer.spot_at(Vector2(3.7, 2.2))
	runner.assert_true(seen == [Vector2i(3, 2)], "predicate receives the integer point")
	layer.spot_at(Vector2(50, 50))
	runner.assert_true(seen.size() == 1, "predicate is not called outside the rectangle")

func _test_buttons(runner: Node) -> void:
	var layer = TlcHotspotLayer.new()
	var log = _record(layer)
	layer.add_rect("box", Rect2i(0, 0, 10, 10))
	runner.assert_true(not layer.handle_input(_button(MOUSE_BUTTON_RIGHT, true, Vector2(5, 5))) and log.is_empty(), "right button misses without the any-button flag")
	layer.any_button = true
	runner.assert_true(layer.handle_input(_button(MOUSE_BUTTON_RIGHT, true, Vector2(5, 5))) and log == ["down box"], "right button hits with the flag")
	log.clear()
	layer.handle_input(_button(MOUSE_BUTTON_LEFT, true, Vector2(5, 5)))
	runner.assert_true(log == ["down box"], "left button still hits with the flag")
	log.clear()
	runner.assert_true(not layer.handle_input(_button(MOUSE_BUTTON_MIDDLE, true, Vector2(5, 5))) and log.is_empty(), "middle button never hits")

func _test_press_release(runner: Node) -> void:
	var layer = TlcHotspotLayer.new()
	var log = _record(layer)
	layer.add_rect("box", Rect2i(0, 0, 10, 10))
	layer.handle_input(_button(MOUSE_BUTTON_LEFT, true, Vector2(5, 5)))
	layer.handle_input(_button(MOUSE_BUTTON_LEFT, false, Vector2(50, 50)))
	runner.assert_true(log == ["down box", "up box"], "press then release emits in order, release may happen elsewhere")
	log.clear()
	layer.handle_input(_button(MOUSE_BUTTON_LEFT, false, Vector2(5, 5)))
	runner.assert_true(log.is_empty(), "release without a press emits nothing")
	layer.handle_input(_button(MOUSE_BUTTON_LEFT, true, Vector2(80, 80)))
	layer.handle_input(_button(MOUSE_BUTTON_LEFT, false, Vector2(5, 5)))
	runner.assert_true(log.is_empty(), "press on empty space then release emits nothing")
	layer.any_button = true
	layer.handle_input(_button(MOUSE_BUTTON_RIGHT, true, Vector2(5, 5)))
	layer.handle_input(_button(MOUSE_BUTTON_LEFT, false, Vector2(5, 5)))
	runner.assert_true(log == ["down box"], "release of another button does not end the press")
	layer.handle_input(_button(MOUSE_BUTTON_RIGHT, false, Vector2(5, 5)))
	runner.assert_true(log == ["down box", "up box"], "release of the pressed button ends it once")

func _test_hover(runner: Node) -> void:
	var layer = TlcHotspotLayer.new()
	var log = _record(layer)
	layer.add_rect("left", Rect2i(0, 0, 10, 10))
	layer.add_rect("right", Rect2i(10, 0, 10, 10))
	layer.handle_input(_motion(Vector2(50, 50)))
	runner.assert_true(log.is_empty(), "motion over nothing emits nothing")
	layer.handle_input(_motion(Vector2(2, 2)))
	layer.handle_input(_motion(Vector2(4, 4)))
	runner.assert_true(log == ["enter left"] and layer.hover_name() == "left", "enter fires once while staying inside")
	layer.handle_input(_motion(Vector2(12, 2)))
	runner.assert_true(log == ["enter left", "leave left", "enter right"], "moving between spots leaves then enters")
	layer.handle_input(_motion(Vector2(50, 50)))
	runner.assert_true(log == ["enter left", "leave left", "enter right", "leave right"] and layer.hover_name() == "", "leaving all spots emits leave once")
	runner.assert_true(not layer.handle_input(_motion(Vector2(2, 2))), "motion is never consumed")

func _test_disabled_and_locked(runner: Node) -> void:
	var layer = TlcHotspotLayer.new()
	var log = _record(layer)
	layer.add_rect("box", Rect2i(0, 0, 10, 10))
	layer.set_enabled("box", false)
	layer.handle_input(_button(MOUSE_BUTTON_LEFT, true, Vector2(5, 5)))
	layer.handle_input(_motion(Vector2(5, 5)))
	runner.assert_true(log.is_empty(), "disabled spot gives no press, release, or hover")
	layer.set_enabled("box", true)
	layer.input_locked = true
	layer.handle_input(_button(MOUSE_BUTTON_LEFT, true, Vector2(5, 5)))
	layer.handle_input(_button(MOUSE_BUTTON_LEFT, false, Vector2(5, 5)))
	runner.assert_true(log.is_empty(), "locked layer gives no press and no release")
	layer.handle_input(_motion(Vector2(5, 5)))
	runner.assert_true(log == ["enter box"], "hover still tracks while locked")
	layer.clear()
	runner.assert_true(layer.hover_name() == "", "clear drops the hover state")

func _test_defaults(runner: Node) -> void:
	var layer = TlcHotspotLayer.new()
	var log = _record(layer)
	layer.add_rect("box", Rect2i(0, 0, 10, 10))
	runner.assert_true(not layer.any_button, "any-button flag defaults off")
	runner.assert_true(layer.handle_input(_button(MOUSE_BUTTON_LEFT, true, Vector2(5, 5))) and log == ["down box"], "left press still activates by default")
