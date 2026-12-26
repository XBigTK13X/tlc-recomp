extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")

var _events: Array = []

func run(runner: Node) -> void:
	_test_order(runner)
	_test_screen_entry(runner)
	_test_catch_up_cap(runner)
	_test_pause(runner)
	_test_deterministic_stepping(runner)
	_test_milliseconds(runner)
	_test_step_timer_rate(runner)
	_test_step_timer_late(runner)

func _test_order(runner: Node) -> void:
	var clock = TlcClock.new()
	var stage = EngineTestSupport.synthetic_stage()
	stage.attach_clock(clock)
	_events.clear()
	var first = EngineTestSupport.synthetic_actor(stage, [[[0, 0, 0], [0, 0, 1], [0, 0, -2]]], 5)
	var second = EngineTestSupport.synthetic_actor(stage, [[[0, 0, 0], [0, 0, 1], [0, 0, -2]]], 1)
	first.cel_drawing.connect(func(_index): _events.append("actor layer 5"))
	second.cel_drawing.connect(func(_index): _events.append("actor layer 1"))
	clock.ticked.connect(func(tick): _events.append("screen " + str(tick)))
	first.play(0)
	second.play(0)
	clock.step_ticks(2)
	runner.assert_true(_events == ["actor layer 1", "actor layer 5", "screen 1", "actor layer 1", "actor layer 5", "screen 2"], "each tick steps all actors in draw order, then the screen")
	stage.free()
	clock.free()

func _test_screen_entry(runner: Node) -> void:
	var clock = TlcClock.new()
	var stage = EngineTestSupport.synthetic_stage()
	stage.attach_clock(clock)
	var actor = EngineTestSupport.synthetic_actor(stage, [[[0, 0, 3], [0, 0, 4], [0, 0, -1]]])
	actor.play(0)
	var seen_by_screen: Array = []
	clock.ticked.connect(func(_tick): seen_by_screen.append(EngineTestSupport.shown_cels(actor)))
	clock.step_ticks(1)
	runner.assert_true(seen_by_screen == [[[3, 0, 0]]], "on screen entry the first actor tick runs before the screen's first on_tick")
	stage.free()
	clock.free()

func _test_catch_up_cap(runner: Node) -> void:
	var clock = TlcClock.new()
	clock.advance(0.05)
	runner.assert_true(clock.tick_count == 0, "less than 100 ms emits no tick")
	clock.advance(0.05)
	runner.assert_true(clock.tick_count == 1, "100 ms of real time emits one tick")
	clock.advance(0.25)
	runner.assert_true(clock.tick_count == 3, "250 ms emits two ticks and keeps the remainder")
	clock.advance(0.05)
	runner.assert_true(clock.tick_count == 4, "the kept remainder completes the next tick")
	clock.advance(2.0)
	runner.assert_true(clock.tick_count == 4 + TlcClock.MAX_CATCH_UP_TICKS, "a hitch emits at most 3 catch-up ticks")
	clock.advance(0.05)
	runner.assert_true(clock.tick_count == 4 + TlcClock.MAX_CATCH_UP_TICKS, "time beyond the cap is dropped, not replayed")
	clock.free()

func _test_pause(runner: Node) -> void:
	var clock = TlcClock.new()
	clock.pause()
	clock.advance(1.0)
	runner.assert_true(clock.is_paused() and clock.tick_count == 0, "a paused clock does not tick")
	clock.resume()
	clock.advance(0.1)
	runner.assert_true(not clock.is_paused() and clock.tick_count == 1, "a resumed clock ticks from fresh time")
	clock.stop()
	clock.advance(1.0)
	clock.step_ticks(3)
	runner.assert_true(clock.tick_count == 1, "a stopped clock never ticks again")
	clock.free()

func _test_deterministic_stepping(runner: Node) -> void:
	var traces: Array = []
	for run_index in 2:
		var clock = TlcClock.new()
		var stage = EngineTestSupport.synthetic_stage()
		stage.attach_clock(clock)
		var actor = EngineTestSupport.synthetic_actor(stage, [[[0, 0, 1], [1, 0, -10]], [[0, 0, 3], [1, 0, -10]], [[0, 0, 4], [1, 0, -10]]])
		actor.play(0)
		var trace: Array = []
		for tick_index in 20:
			clock.step_ticks(1)
			trace.append(EngineTestSupport.shown_cels(actor))
		traces.append(trace)
		stage.free()
		clock.free()
	runner.assert_true(traces[0] == traces[1], "step_ticks with a seeded stage replays identically")

func _test_milliseconds(runner: Node) -> void:
	var clock = TlcClock.new()
	var reports: Array = []
	clock.advanced.connect(func(milliseconds): reports.append(milliseconds))
	for frame_index in 60:
		clock.advance(0.016667)
	runner.assert_true(reports.size() == 60 and _sum(reports) == 1000, "odd deltas are reported once each with no remainder lost")
	reports.clear()
	clock.advance(0.0004)
	runner.assert_true(reports.is_empty(), "less than a millisecond is kept for later")
	clock.advance(0.0006)
	runner.assert_true(reports == [1], "the kept time completes a millisecond")
	reports.clear()
	clock.advance(2.0)
	runner.assert_true(reports == [TlcClock.MAX_CATCH_UP_TICKS * 100], "a stall is cut to the time of the catch-up ticks")
	reports.clear()
	clock.pause()
	clock.advance(0.05)
	runner.assert_true(reports.is_empty(), "a paused clock reports no time")
	clock.resume()
	clock.advance(0.05)
	clock.stop()
	clock.advance(0.05)
	runner.assert_true(reports == [50], "a resumed clock reports fresh time and a stopped clock none")
	clock.free()

func _test_step_timer_rate(runner: Node) -> void:
	for expected in [[83, 11], [125, 7]]:
		var timer = TlcStepTimer.create(expected[0])
		var steps = 0
		for frame_index in 62:
			if timer.advance(16):
				steps += 1
		runner.assert_true(steps == expected[1], "a %d ms period on 16 ms frames keeps its rate" % expected[0])

func _test_step_timer_late(runner: Node) -> void:
	var timer = TlcStepTimer.create(125)
	runner.assert_true(not timer.advance(125) and timer.advance(1), "the first step is due after one period")
	timer.restart()
	var within = [timer.advance(312), timer.advance(0), timer.advance(0)]
	runner.assert_true(within == [true, true, false], "a delay within the allowed one is caught up, one step per call")
	timer.restart()
	var beyond = [timer.advance(313), timer.advance(0), timer.advance(125), timer.advance(1)]
	runner.assert_true(beyond == [true, false, false, true], "a longer delay counts the next step from now")
	var strict = TlcStepTimer.create(83, 0)
	var dropped = [strict.advance(167), strict.advance(0), strict.advance(84)]
	runner.assert_true(dropped == [true, false, true], "the allowed delay can be set")

static func _sum(values: Array) -> int:
	var total = 0
	for value in values:
		total += value
	return total
