extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")

var _events: Array = []

func run(runner: Node) -> void:
	_test_order(runner)
	_test_screen_entry(runner)
	_test_catch_up_cap(runner)
	_test_pause(runner)
	_test_deterministic_stepping(runner)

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
