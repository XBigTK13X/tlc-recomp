extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const RATE = 83
const WALK_TRACK = [[0, 0, 0], [10, 0, 1], [20, 0, 2], [0, 0, -2], [0, 0, -1]]
const HOLD_TRACK = [[0, 0, 0], [0, 0, -4], [5, 0, 1], [9, 0, 2], [0, 0, -1]]

var _stage: TlcStage

func run(runner: Node) -> void:
	for test_name in [
		"_test_defaults", "_test_own_rate", "_test_late_step", "_test_no_blank_frame", "_test_same_rate_stays_together",
		"_test_frozen", "_test_held", "_test_repeated_held_cel", "_test_end_and_hide", "_test_replay_from_signal",
		"_test_rate_from_sheet", "_test_show_event", "_test_play_on_from_event", "_test_mirrored", "_test_mirrored_before_start",
		"_test_mirrored_picture_and_edge", "_test_place_corner", "_test_repeat_count", "_test_repeat_count_on_ticks",
		"_test_layer_set_order", "_test_opaque_point", "_test_clock",
	]:
		_stage = EngineTestSupport.synthetic_stage()
		call(test_name, runner)
		_stage.free()

func _actor(events: Array, rate: int = RATE, layer: int = 0) -> TlcActor:
	var actor = EngineTestSupport.synthetic_actor(_stage, [events], layer)
	actor.frame_milliseconds = rate
	return actor

func _cels(actor: TlcActor) -> Array:
	return EngineTestSupport.shown_cels(actor)

func _cel(actor: TlcActor) -> int:
	return actor.drawn_cels[0].cel if actor.drawn_cels.size() == 1 else -1

func _count(actor_signal: Signal) -> Array:
	var counter = [0]
	actor_signal.connect(func(): counter[0] += 1)
	return counter

func _test_defaults(runner: Node) -> void:
	var actor = _actor(HOLD_TRACK, 0)
	var drawn: Array = []
	actor.cel_drawing.connect(func(index): drawn.append(index))
	actor.play(0)
	_stage.advance_actors(1000)
	runner.assert_true(_cels(actor).is_empty() and actor.steps_on_ticks(), "without a rate time does nothing and play draws nothing before the tick")
	_stage.step_actors()
	_stage.step_actors()
	_stage.step_actors()
	runner.assert_true(_cels(actor) == [[1, 5, 0]] and drawn == [0, 2, 2], "without a rate a held cel is drawn on every tick")
	actor.resume()
	_stage.step_actors()
	runner.assert_true(_cels(actor) == [[2, 9, 0]], "by default resume goes on to the next cel")
	actor.hide_actor()
	runner.assert_true(_cel(actor) == 2, "without a rate a hidden actor is cleared by the next tick")
	_stage.step_actors()
	runner.assert_true(_cels(actor).is_empty(), "the tick clears it")

func _test_own_rate(runner: Node) -> void:
	var actor = _actor(WALK_TRACK)
	actor.play(0)
	runner.assert_true(_cel(actor) == 0, "the first cel shows at once")
	_stage.step_actors()
	_stage.advance_actors(82)
	runner.assert_true(_cel(actor) == 0, "ticks do not step it and the first cel stays 83 ms")
	_stage.advance_actors(1)
	runner.assert_true(_cels(actor) == [[1, 10, 0]], "the second cel comes after 83 ms")
	var changes: Array = []
	actor.cel_drawing.connect(func(_index): changes.append(_stage.elapsed_milliseconds))
	for ii in 52:
		_stage.advance_actors(16)
	runner.assert_true(changes == [179, 259, 339, 419, 499, 595, 675, 755, 835, 915], "on 16 ms frames each cel comes on the first frame at or after its time")

func _test_late_step(runner: Node) -> void:
	var actor = _actor(WALK_TRACK)
	actor.play(0)
	_stage.advance_actors(207)
	runner.assert_true(_cel(actor) == 1, "a late pass makes one step")
	_stage.advance_actors(1)
	runner.assert_true(_cel(actor) == 2, "a delay within half a frame of the next deadline is caught up")
	actor.play(0)
	_stage.advance_actors(208)
	_stage.advance_actors(82)
	runner.assert_true(_cel(actor) == 1, "a longer delay counts from now")
	_stage.advance_actors(1)
	runner.assert_true(_cel(actor) == 2, "and the next cel comes a whole frame later")

func _test_no_blank_frame(runner: Node) -> void:
	var actor = _actor(WALK_TRACK)
	actor.play(0)
	var shown: Array = []
	for ii in 40:
		_stage.advance_actors(16)
		_stage.step_actors()
		shown.append(actor.drawn_cels.size())
	runner.assert_true(shown.count(1) == 40, "a cel stays until the next one replaces it, across the loop too")

func _test_same_rate_stays_together(runner: Node) -> void:
	var first = _actor(WALK_TRACK)
	var second = _actor(WALK_TRACK)
	_stage.advance_actors(37)
	first.play(0)
	second.play(0)
	var together = true
	for milliseconds in [16, 90, 7, 300, 41, 83, 500, 16, 16, 16]:
		_stage.advance_actors(milliseconds)
		together = together and _cel(first) == _cel(second)
	runner.assert_true(together, "two actors with one rate and one start stay together through late passes")

func _test_frozen(runner: Node) -> void:
	var actor = _actor(WALK_TRACK)
	actor.play(0)
	_stage.advance_actors(50)
	actor.frozen = true
	_stage.advance_actors(1000)
	runner.assert_true(_cel(actor) == 0, "a frozen actor does not step")
	actor.frozen = false
	_stage.advance_actors(32)
	runner.assert_true(_cel(actor) == 0, "frozen time does not count")
	_stage.advance_actors(1)
	runner.assert_true(_cel(actor) == 1, "the cel gets the rest of its time")
	actor.stop()
	actor.frozen = true
	actor.play(0)
	_stage.advance_actors(500)
	actor.frozen = false
	_stage.advance_actors(1)
	runner.assert_true(_cel(actor) == 0, "a play asked for while frozen starts with its first cel afterwards")

func _test_held(runner: Node) -> void:
	var actor = _actor(HOLD_TRACK)
	var held = _count(actor.held)
	actor.play(0)
	_stage.advance_actors(83)
	_stage.advance_actors(1000)
	runner.assert_true(held == [1] and _cels(actor) == [[1, 5, 0]] and actor.state == TlcActor.ActorState.HELD, "a pause shows the next cel and waits")
	actor.resume()
	_stage.advance_actors(16)
	runner.assert_true(_cel(actor) == 2, "by default resume goes on to the next cel")

func _test_repeated_held_cel(runner: Node) -> void:
	var actor = _actor(HOLD_TRACK)
	actor.repeats_held_cel = true
	var drawn: Array = []
	actor.cel_drawing.connect(func(index): drawn.append(index))
	actor.play(0)
	_stage.advance_actors(83)
	runner.assert_true(_cel(actor) == 1 and drawn == [0], "the held cel shows without its event")
	actor.resume()
	_stage.advance_actors(16)
	runner.assert_true(_cel(actor) == 1 and drawn == [0, 2], "after resume the cel is still there and its event comes")
	_stage.advance_actors(66)
	runner.assert_true(_cel(actor) == 1, "it stays for one whole frame")
	_stage.advance_actors(1)
	runner.assert_true(_cel(actor) == 2 and drawn == [0, 2, 3], "then the next cel follows")
	var ticking = _actor(HOLD_TRACK, 0)
	ticking.repeats_held_cel = true
	ticking.play(0)
	for ii in 3:
		_stage.step_actors()
	ticking.resume()
	_stage.step_actors()
	runner.assert_true(_cel(ticking) == 1, "on ticks the held cel gets one more tick")
	_stage.step_actors()
	runner.assert_true(_cel(ticking) == 2, "then the next cel follows on ticks")

func _test_end_and_hide(runner: Node) -> void:
	var actor = _actor([[0, 0, 0], [0, 0, -1]])
	var finished = _count(actor.finished)
	actor.play(0)
	_stage.advance_actors(83)
	runner.assert_true(finished == [1] and _cels(actor).is_empty() and not actor.is_active(), "the end hides the actor at once")
	actor.play(0)
	actor.hide_actor()
	runner.assert_true(_cels(actor).is_empty() and not actor.is_active(), "hiding clears the cel at once")

func _test_replay_from_signal(runner: Node) -> void:
	var actor = _actor([[0, 0, 0], [7, 0, -500], [0, 0, 1], [0, 0, 2], [0, 0, -1]])
	var restart = func(_code, _event): actor.show_event(3)
	actor.screen_callback.connect(restart)
	actor.play(0)
	_stage.advance_actors(83)
	runner.assert_true(_cel(actor) == 2, "an event shown from a signal is not drawn over by the step that raised it")
	actor.screen_callback.disconnect(restart)
	actor.screen_callback.connect(func(_code, _event): actor.hide_actor())
	actor.play(0)
	_stage.advance_actors(83)
	runner.assert_true(_cels(actor).is_empty() and not actor.is_active(), "an actor hidden from a signal stays hidden")

func _test_rate_from_sheet(runner: Node) -> void:
	var description = {
		"track_count": 1, "cel_count": 1, "meta": [], "uses_absolute_coordinates": false, "frame_milliseconds": 125,
		"tracks": [[{"x": 0, "y": 0, "code": 0, "flags": 0}]], "cels": [{"atlas_x": 0, "atlas_y": 0, "width": 2, "height": 2}],
	}
	var image = Image.create_empty(2, 2, false, Image.FORMAT_LA8)
	var actor = _actor(WALK_TRACK, 0)
	actor.load_sheet(TlcAnimationSheet.from_pack_data("TEST:2", description, image))
	runner.assert_true(actor.frame_milliseconds == 125, "an actor takes the rate of its sheet")
	description.erase("frame_milliseconds")
	actor = _actor(WALK_TRACK, 0)
	actor.load_sheet(TlcAnimationSheet.from_pack_data("TEST:3", description, image))
	runner.assert_true(actor.steps_on_ticks(), "a sheet without a rate leaves the actor on ticks")

func _test_show_event(runner: Node) -> void:
	var actor = _actor([[0, 0, 0], [10, 0, 1], [0, 0, -4], [20, 0, 2], [0, 0, -1], [30, 0, 3]])
	actor.show_event(1)
	runner.assert_true(_cels(actor) == [[1, 10, 0]] and actor.event_index == 1 and actor.is_active(), "a cel event shows at once")
	_stage.advance_actors(1000)
	runner.assert_true(_cel(actor) == 1, "and stays")
	actor.show_event(2)
	runner.assert_true(_cel(actor) == 1 and actor.event_index == 2, "a command keeps the picture")
	actor.show_event(-7)
	runner.assert_true(_cel(actor) == 0 and actor.event_index == 0, "an index below 0 is 0")
	actor.show_event(99)
	runner.assert_true(_cel(actor) == 0 and actor.event_index == 4, "an index past the end is the end event")
	var ticking = _actor(WALK_TRACK, 0)
	ticking.show_event(1)
	_stage.step_actors()
	_stage.step_actors()
	runner.assert_true(_cels(ticking) == [[1, 10, 0]], "on ticks the event stays too")

func _test_play_on_from_event(runner: Node) -> void:
	var actor = _actor(WALK_TRACK)
	actor.show_event(1)
	actor.resume()
	_stage.advance_actors(16)
	runner.assert_true(_cel(actor) == 1, "playing on starts with the event")
	_stage.advance_actors(67)
	runner.assert_true(_cel(actor) == 2, "and goes on from there")
	actor.show_event(0)
	_stage.advance_actors(83)
	runner.assert_true(_cel(actor) == 0, "an event set while playing is the next one played")
	_stage.advance_actors(83)
	runner.assert_true(_cel(actor) == 1, "then its followers")

func _test_mirrored(runner: Node) -> void:
	var actor = _actor(WALK_TRACK)
	actor.set_base_position(Vector2i(100, 50))
	actor.play(0)
	_stage.advance_actors(83)
	actor.mirrored = true
	var sprite: Sprite2D = actor.get_child(0)
	runner.assert_true(_cels(actor) == [[1, 110, 50]] and sprite.flip_h and sprite.scale == Vector2.ONE, "the cel flips in place, without a negative scale")
	_stage.advance_actors(83)
	runner.assert_true(_cels(actor) == [[2, 100, 50]], "from then on the right edge follows the offsets, negated")
	actor.move_to(actor.base_position + Vector2i(3, 4))
	runner.assert_true(_cels(actor) == [[2, 103, 54]], "a mirrored actor moves like any other")
	actor.mirrored = false
	runner.assert_true(_cels(actor) == [[2, 103, 54]] and not sprite.flip_h, "flipping back is in place too")
	_stage.advance_actors(83)
	runner.assert_true(_cels(actor) == [[0, 83, 54]], "and the left edge follows the offsets again")

func _test_mirrored_before_start(runner: Node) -> void:
	var actor = _actor([[6, 0, 0], [16, 0, 1], [0, 0, -1]])
	actor.set_base_position(Vector2i(100, 0))
	actor.mirrored = true
	actor.play(0)
	runner.assert_true(_cels(actor) == [[0, 106, 0]], "an actor flipped before it starts shows its first cel in the same place")
	_stage.advance_actors(83)
	runner.assert_true(_cels(actor) == [[1, 96, 0]], "and moves the other way")

func _test_mirrored_picture_and_edge(runner: Node) -> void:
	var actor = _actor([[0, 0, 0]])
	actor.set_base_position(Vector2i(20, 0))
	actor.play(0)
	actor.mirrored = true
	actor.left_edge = 21
	var sprite: Sprite2D = actor.get_child(0)
	runner.assert_true(sprite.region_rect == Rect2(0, 0, 3, 4) and sprite.position == Vector2(21, 0), "the left edge cuts the other side of a mirrored cel")
	var saved = actor.picture()
	actor.mirrored = false
	actor.show_event(0)
	actor.restore_picture(saved)
	runner.assert_true(actor.mirrored and sprite.flip_h and _cels(actor) == [[0, 20, 0]], "a restored picture is mirrored again")

func _test_place_corner(runner: Node) -> void:
	var actor = _actor([[6, 3, 0], [16, 3, 1], [0, 0, -1]])
	actor.place_corner(Vector2i(40, 30))
	actor.play(0)
	runner.assert_true(_cels(actor) == [[0, 40, 30]], "before the start the corner is that of the first cel")
	_stage.advance_actors(83)
	runner.assert_true(_cels(actor) == [[1, 50, 30]], "later cels move by the difference of the offsets")
	actor.place_corner(Vector2i(70, 60))
	runner.assert_true(_cels(actor) == [[1, 70, 60]], "the cel on show moves at once")
	actor.mirrored = true
	actor.place_corner(Vector2i(80, 60))
	actor.show_event(0)
	runner.assert_true(_cels(actor) == [[0, 90, 60]], "a mirrored cel is placed by its left corner too")

func _test_repeat_count(runner: Node) -> void:
	var actor = _actor([[0, 0, 0], [0, 0, -4], [0, 0, 1], [0, 0, -2], [0, 0, -1]])
	var held = _count(actor.held)
	var looped = _count(actor.looped)
	var shown: Array = []
	actor.play(0, 0, TlcActor.NO_END_FRAME, 2)
	for ii in 6:
		shown.append(_cel(actor))
		_stage.advance_actors(83)
	runner.assert_true(shown == [0, 1, 0, 1, 1, 1] and held == [1] and looped == [1], "two runs pass over the pause, then the last cel stays and held comes once")
	runner.assert_true(actor.state == TlcActor.ActorState.HELD, "the actor is held")
	var ending = _actor([[0, 0, 0], [0, 0, 1], [0, 0, -1]])
	var finished = _count(ending.finished)
	ending.play(0, 0, TlcActor.NO_END_FRAME, 1)
	_stage.advance_actors(83)
	_stage.advance_actors(83)
	runner.assert_true(_cel(ending) == 1 and ending.state == TlcActor.ActorState.HELD and finished == [0], "with a count the end event holds the last cel too")
	ending.resume()
	_stage.advance_actors(83)
	runner.assert_true(finished == [1] and not ending.is_active(), "once the count is used up the end is the end")

func _test_repeat_count_on_ticks(runner: Node) -> void:
	var actor = _actor(WALK_TRACK, 0)
	var held = _count(actor.held)
	actor.play(0, 0, TlcActor.NO_END_FRAME, 1)
	var shown: Array = []
	for ii in 6:
		_stage.step_actors()
		shown.append(_cel(actor))
	runner.assert_true(shown == [0, 1, 2, 2, 2, 2] and held == [1], "on ticks the last cel stays as well")

func _test_layer_set_order(runner: Node) -> void:
	_stage.orders_equal_layers_by_layer_set = true
	var first = _actor(WALK_TRACK, RATE, 2)
	var second = _actor(WALK_TRACK, RATE, 2)
	var lower = _actor(WALK_TRACK, RATE, 1)
	second.play(0)
	first.play(0)
	lower.play(0)
	runner.assert_true(_stage.active_actors() == [lower, first, second], "equal layers keep the order in which the layer was set, not of the start")
	first.hide_actor()
	first.play(0)
	runner.assert_true(_stage.active_actors() == [lower, first, second], "hiding and showing does not change it")
	first.hide_actor()
	first.layer = 2
	first.play(0)
	runner.assert_true(_stage.active_actors() == [lower, second, first], "setting the layer again goes in front, for a hidden actor too")

func _test_opaque_point(runner: Node) -> void:
	var image = Image.create_empty(8, 4, false, Image.FORMAT_LA8)
	image.set_pixel(4, 1, Color(0.0, 0.0, 0.0, 1.0))
	var regions: Array[Rect2i] = [Rect2i(0, 0, 4, 4), Rect2i(4, 0, 4, 4)]
	var actor = _actor([[0, 0, 1], [0, 0, -1]])
	actor.load_sheet(TlcAnimationSheet.create("TEST:4", actor.sheet.tracks, regions, ImageTexture.create_from_image(image)))
	actor.set_base_position(Vector2i(20, 10))
	runner.assert_true(not actor.is_opaque_at(Vector2i(20, 11)), "nothing drawn is hit nowhere")
	actor.show_event(0)
	runner.assert_true(actor.is_opaque_at(Vector2i(20, 11)), "an opaque pixel is hit, black too")
	runner.assert_true(not actor.is_opaque_at(Vector2i(23, 11)) and not actor.is_opaque_at(Vector2i(19, 11)) and not actor.is_opaque_at(Vector2i(20, 14)), "clear pixels and points outside are not")
	actor.mirrored = true
	runner.assert_true(actor.is_opaque_at(Vector2i(23, 11)) and not actor.is_opaque_at(Vector2i(20, 11)), "the test follows the mirror")

func _test_clock(runner: Node) -> void:
	var clock = TlcClock.new()
	_stage.attach_clock(clock)
	var actor = _actor(WALK_TRACK)
	actor.play(0)
	clock.advance(0.083)
	runner.assert_true(_cel(actor) == 1, "the clock's time steps the actor")
	clock.pause()
	clock.advance(0.2)
	clock.resume()
	runner.assert_true(_cel(actor) == 1, "a paused clock does not")
	_stage.detach_clock()
	clock.advance(0.2)
	runner.assert_true(_cel(actor) == 1, "nor does a detached one")
	clock.free()
