extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const RECT = Rect2i(100, 50, 16, 126)
const MIDDLE = 108
const UP = 52
const DOWN = 173
const INK = 1
const TRACK_INK = 2
const DISABLED_INK = 3
const PAGE = 5
const MAXIMUM = 20

class BarScreen extends TlcScreen:
	var bar: TlcScrollBar = null
	var spots: Array = []

	func on_pointer(event: InputEventMouse) -> bool:
		return bar != null and bar.handle_input(event)

	func on_hotspot(spot_name: String) -> void:
		spots.append(spot_name)

	func on_tick() -> void:
		if bar != null:
			bar.tick()

var _reports: Array = []

func run(runner: Node) -> void:
	_test_arrows(runner)
	_test_paging(runner)
	_test_drag(runner)
	_test_release_and_exit(runner)
	_test_single_page(runner)
	_test_screen(runner)

func _bar(range_maximum: int = MAXIMUM) -> TlcScrollBar:
	var bar = TlcScrollBar.create(RECT, INK, TRACK_INK, DISABLED_INK, PAGE)
	bar.set_range(range_maximum)
	bar.value_changed.connect(func(value: int): _reports.append(value))
	_reports.clear()
	return bar

func _press(bar: TlcScrollBar, point_y: int) -> bool:
	return bar.handle_input(EngineTestSupport.mouse_press(Vector2(MIDDLE, point_y)))

func _release(bar: TlcScrollBar, point: Vector2 = Vector2(MIDDLE, 0)) -> bool:
	return bar.handle_input(EngineTestSupport.mouse_press(point, MOUSE_BUTTON_LEFT, false))

func _motion(point: Vector2, mask: int = MOUSE_BUTTON_MASK_LEFT) -> InputEventMouseMotion:
	var event = InputEventMouseMotion.new()
	event.position = point
	event.button_mask = mask
	return event

func _click(bar: TlcScrollBar, point_y: int) -> void:
	_press(bar, point_y)
	_release(bar)

func _drag(bar: TlcScrollBar, target_y: int) -> void:
	_press(bar, bar.thumb_rect().position.y + 3)
	bar.handle_input(_motion(Vector2(MIDDLE, target_y)))
	_release(bar)

func _test_arrows(runner: Node) -> void:
	var bar = _bar()
	_click(bar, UP)
	runner.assert_true(bar.value == 0 and _reports.is_empty(), "up arrow clamps at the first row")
	_click(bar, DOWN)
	_click(bar, DOWN)
	_click(bar, UP)
	runner.assert_true(bar.value == 1 and _reports == [1, 2, 1], "arrows step one row each")
	bar.set_value(MAXIMUM - 1)
	_reports.clear()
	_press(bar, DOWN)
	bar.tick()
	bar.tick()
	_release(bar)
	bar.tick()
	runner.assert_true(bar.value == MAXIMUM and _reports == [MAXIMUM], "a held arrow repeats and clamps at the last row")
	bar.set_value(100)
	runner.assert_true(bar.value == MAXIMUM, "set_value clamps high")
	bar.set_value(-4)
	runner.assert_true(bar.value == 0, "set_value clamps low")
	runner.assert_true(not _press(bar, RECT.position.y - 1) and not bar.held, "a press outside the bar is not taken")
	bar.free()

func _test_paging(runner: Node) -> void:
	var bar = _bar()
	_press(bar, 120)
	runner.assert_true(bar.value == PAGE, "a press below the thumb pages down")
	for ii in 10:
		bar.tick()
	runner.assert_true(not bar.dragging and bar.value == PAGE * 3, "held paging does not reverse once the thumb passes the pointer")
	_release(bar)
	bar.set_value(0)
	_press(bar, 111)
	bar.tick()
	bar.tick()
	runner.assert_true(bar.dragging and bar.value == PAGE * 2, "a thumb that pages onto the pointer is picked up")
	_release(bar)
	bar.set_value(MAXIMUM)
	_click(bar, 80)
	runner.assert_true(bar.value == MAXIMUM - PAGE, "a press above the thumb pages up")
	bar.free()

func _test_drag(runner: Node) -> void:
	var bar = _bar()
	_drag(bar, 1000)
	runner.assert_true(bar.value == MAXIMUM and _reports == [MAXIMUM], "drag to the bottom end")
	_drag(bar, -1000)
	runner.assert_true(bar.value == 0, "drag to the top end")
	_reports.clear()
	_press(bar, bar.thumb_rect().position.y + 3)
	bar.handle_input(_motion(Vector2(MIDDLE, 113)))
	var dragged = bar.thumb_rect()
	runner.assert_true(dragged.position.y > 100 and _reports.is_empty(), "the thumb follows the pointer before the row is reported")
	bar.tick()
	runner.assert_true(bar.dragging and bar.value == 0, "ticks do nothing during a drag")
	_release(bar)
	runner.assert_true(bar.value == MAXIMUM / 2 and _reports == [MAXIMUM / 2], "drag to the middle reports the middle row")
	bar.free()

func _test_release_and_exit(runner: Node) -> void:
	var bar = _bar()
	_press(bar, bar.thumb_rect().position.y + 3)
	bar.handle_input(_motion(Vector2(MIDDLE, 1000)))
	runner.assert_true(_release(bar, Vector2(400, 300)) and bar.value == MAXIMUM and not bar.held, "release outside the bar commits the drag")
	bar.set_value(0)
	_press(bar, bar.thumb_rect().position.y + 3)
	bar.handle_input(_motion(Vector2(MIDDLE, 113)))
	bar.handle_input(_motion(Vector2(400, 1000)))
	runner.assert_true(not bar.dragging and bar.held and bar.value == MAXIMUM / 2, "leaving the bar sideways ends the drag at the last row")
	bar.tick()
	runner.assert_true(bar.value == MAXIMUM / 2, "a held pointer outside the bar does nothing")
	bar.handle_input(_motion(Vector2(400, 300), 0))
	runner.assert_true(not bar.held, "motion without the button ends the hold")
	runner.assert_true(not bar.handle_input(_motion(Vector2(MIDDLE, DOWN))), "motion without a press is not taken")
	bar.free()

func _test_single_page(runner: Node) -> void:
	var bar = _bar(0)
	runner.assert_true(_press(bar, DOWN), "an inert bar still takes its own presses")
	bar.tick()
	_release(bar)
	_click(bar, 120)
	runner.assert_true(bar.value == 0 and _reports.is_empty(), "a range that fits one page never scrolls")
	runner.assert_true(bar.thumb_rect() == Rect2i() and bar.up_arrow.ink == DISABLED_INK, "an inert bar hides the thumb and greys the arrows")
	bar.set_range(MAXIMUM)
	runner.assert_true(bar.thumb_rect() != Rect2i() and bar.up_arrow.ink == INK, "a longer range enables the bar")
	bar.set_value(MAXIMUM)
	bar.set_range(3)
	runner.assert_true(bar.value == 3, "shrinking the range clamps the row")
	runner.assert_true(bar.up_arrow.covers(7, 1) and not bar.up_arrow.covers(0, 1) and bar.down_arrow.covers(7, 6), "arrows are triangles with the apex outward")
	bar.free()

func _test_screen(runner: Node) -> void:
	var clock = TlcClock.new()
	var stage = EngineTestSupport.synthetic_stage()
	var flow = TlcScreenFlow.create(stage, clock)
	runner.add_child(clock)
	runner.add_child(stage)
	stage.add_child(flow)
	var screen = BarScreen.new()
	flow.goto(screen)
	screen.bar = _bar()
	screen.add_widget(screen.bar)
	screen.hotspots.add_rect("behind", Rect2i(0, 0, 512, 384))
	flow.handle_input(EngineTestSupport.mouse_press(Vector2(MIDDLE, DOWN)))
	clock.step_ticks(2)
	flow.handle_input(EngineTestSupport.mouse_press(Vector2(10, 10), MOUSE_BUTTON_LEFT, false))
	runner.assert_true(screen.bar.value > 1 and not screen.bar.held and screen.spots.is_empty(), "the flow delivers press, ticks and release to the bar")
	flow.handle_input(EngineTestSupport.mouse_press(Vector2(10, 10)))
	runner.assert_true(screen.spots == ["behind"], "presses the bar ignores still reach hotspots")
	var bar = screen.bar
	flow.close_all()
	runner.assert_true(not is_instance_valid(bar), "closing the screen frees its widgets")
	for part in [stage, clock]:
		runner.remove_child(part)
		part.free()
