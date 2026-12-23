extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const BANNER_SHEET_KEY = Rr1Assets.BOOT_COMET_AND_BANNER
const BANNER_CEL = 23
const BANNER_POSITION = Vector2i(15, 159)

var _stage: TlcStage

func run(runner: Node) -> void:
	for test_name in [
		"_test_cel_and_composite", "_test_end", "_test_loop", "_test_hold", "_test_jump_to_label",
		"_test_set_base_position", "_test_add_base", "_test_switch_track", "_test_attached_sound",
		"_test_yield", "_test_linked_actor", "_test_no_operation_and_flag", "_test_repeat",
		"_test_stop_sound", "_test_screen_callback", "_test_idle", "_test_command_guard", "_test_cel_clipping",
		"_test_frame_range", "_test_show_frame", "_test_keep_last_frame", "_test_cels_past_edges",
		"_test_move_to", "_test_left_edge", "_test_restore_picture", "_test_equal_layer_order", "_test_default_end_clip_and_order",
	]:
		_stage = EngineTestSupport.synthetic_stage()
		call(test_name, runner)
		_stage.free()
	_test_retail_banner(runner)

func _actor(track_events: Array, layer: int = 0) -> TlcActor:
	return EngineTestSupport.synthetic_actor(_stage, track_events, layer)

func _tick(count: int = 1) -> void:
	for tick_index in count:
		_stage.step_actors()

func _cels(actor: TlcActor) -> Array:
	return EngineTestSupport.shown_cels(actor)

func _test_cel_and_composite(runner: Node) -> void:
	var actor = _actor([[[10, 20, 0], [2, 0, -3], [1, 1, 1], [2, 2, 2], [5, 5, 3], [0, 0, -1]]])
	actor.set_base_position(Vector2i(100, 50))
	actor.play(0)
	_tick()
	runner.assert_true(_cels(actor) == [[0, 110, 70]] and actor.event_index == 1, "cel event draws at base + event offset and ends the tick")
	_tick()
	runner.assert_true(_cels(actor) == [[1, 101, 51], [2, 102, 52]] and actor.event_index == 4, "SET_COMPOSITE_COUNT draws that many consecutive cels in one tick")
	_tick()
	runner.assert_true(_cels(actor) == [[3, 105, 55]], "composite count returns to 1 on the next tick")

func _test_end(runner: Node) -> void:
	var actor = _actor([[[0, 0, 0], [0, 0, -1]]])
	var finished_count = [0]
	actor.finished.connect(func(): finished_count[0] += 1)
	actor.play(0)
	_tick(2)
	runner.assert_true(actor.state == TlcActor.ActorState.STOPPED and actor.event_index == 0 and not actor.is_active(), "END stops the actor, rewinds to event 0, and leaves the draw list")
	runner.assert_true(_cels(actor).is_empty() and finished_count[0] == 1 and actor.loop_count == 0, "END hides the actor and emits finished once")
	_tick()
	runner.assert_true(finished_count[0] == 1, "a stopped actor is not stepped")

func _test_loop(runner: Node) -> void:
	var actor = _actor([[[0, 0, 0], [0, 0, 1], [0, 0, -2]]])
	var looped_count = [0]
	actor.looped.connect(func(): looped_count[0] += 1)
	actor.play(0)
	_tick(3)
	runner.assert_true(_cels(actor) == [[0, 0, 0]] and actor.loop_count == 1 and looped_count[0] == 1, "LOOP counts, jumps to event 0, and draws in the same tick")

func _test_hold(runner: Node) -> void:
	var actor = _actor([[[0, 0, 0], [0, 0, -4], [0, 0, 1], [0, 0, 2], [0, 0, -1]]])
	var held_count = [0]
	actor.held.connect(func(): held_count[0] += 1)
	actor.play(0)
	_tick(2)
	runner.assert_true(actor.state == TlcActor.ActorState.HELD and _cels(actor) == [[1, 0, 0]], "HOLD draws the following cel in the same tick")
	runner.assert_true(actor.event_index == 1 and actor.resume_index == 3, "a held actor rewinds to the hold event and remembers the event after the cel")
	_tick(5)
	runner.assert_true(_cels(actor) == [[1, 0, 0]] and held_count[0] == 1, "a held actor keeps showing its cel and emits held once")
	actor.resume()
	_tick()
	runner.assert_true(actor.state == TlcActor.ActorState.PLAYING and _cels(actor) == [[2, 0, 0]], "resume continues after the held cel")

func _test_jump_to_label(runner: Node) -> void:
	var actor = _actor([[[7, 0, -7], [0, 0, 0], [7, 0, -5]]])
	actor.play(0)
	_tick(2)
	runner.assert_true(_cels(actor) == [[0, 0, 0]] and actor.label == 7 and actor.label_start_index == 1, "JUMP_TO_LABEL to the current label goes to the label start")
	var scan_actor = _actor([[[0, 0, 0], [9, 0, -5], [0, 0, 1], [9, 0, 2], [0, 0, 3], [0, 0, -1]]])
	scan_actor.play(0)
	_tick(2)
	runner.assert_true(_cels(scan_actor) == [[2, 9, 0]], "JUMP_TO_LABEL to another label scans for the last matching event before END")

func _test_set_base_position(runner: Node) -> void:
	var actor = _actor([[[30, -1, -6], [0, 0, 0], [-1, 40, -6], [0, 0, 1], [3, 1, -10], [0, 0, -1]], [[0, 0, 2], [0, 0, -1]]])
	actor.set_base_position(Vector2i(5, 6))
	actor.play(0)
	_tick()
	runner.assert_true(_cels(actor) == [[0, 30, 6]], "SET_BASE_POSITION sets x when x >= 0 and keeps y when y < 0")
	_tick()
	runner.assert_true(_cels(actor) == [[1, 30, 40]], "SET_BASE_POSITION sets y when y >= 0 and keeps x when x < 0")
	_tick()
	runner.assert_true(_cels(actor) == [[2, 30, 40]] and actor.track_index == 1, "the base position persists across a track switch")

func _test_add_base(runner: Node) -> void:
	var actor = _actor([[[3, 0, -8], [4, 0, -9], [0, 0, 0], [0, 0, -1]]])
	actor.set_base_position(Vector2i(10, 10))
	actor.play(0)
	_tick()
	runner.assert_true(_cels(actor) == [[0, 13, 14]], "ADD_BASE_X and ADD_BASE_Y add the event x to the base")

func _test_switch_track(runner: Node) -> void:
	var fixed = _actor([[[0, 0, 0], [3, 2, -10], [0, 0, -1]], [[0, 0, 1]], [[2, 0, -3], [0, 0, 2], [0, 0, 3], [0, 0, -1]]])
	fixed.play(0)
	_tick(2)
	runner.assert_true(fixed.track_index == 2 and _cels(fixed) == [[2, 0, 0], [3, 0, 0]], "SWITCH_TRACK mode 3 switches to track y and continues in the same tick")
	var composite = _actor([[[2, 0, -3], [3, 1, -10]], [[0, 0, 1], [0, 0, 2], [0, 0, -1]]])
	composite.play(0)
	_tick()
	runner.assert_true(_cels(composite) == [[1, 0, 0]], "SWITCH_TRACK resets the composite count to 1")
	var no_switch = _actor([[[2, 9, -10], [0, 0, 4], [0, 0, -1]], [[0, 0, 1]]])
	no_switch.play(0)
	_tick()
	runner.assert_true(no_switch.track_index == 0 and _cels(no_switch) == [[4, 0, 0]], "SWITCH_TRACK mode 2 does nothing")
	var counts = {}
	var random_actor = _actor([[[0, 0, 0], [1, 0, -10]], [[0, 0, 1], [1, 0, -10]], [[0, 0, 2], [1, 0, -10]], [[0, 0, 3], [1, 0, -10]]])
	random_actor.play(1)
	for tick_index in 200:
		_tick()
		counts[random_actor.track_index] = true
	runner.assert_true(counts.keys().size() == 4 and counts.has(0), "SWITCH_TRACK mode 1 picks rand() % track_count across all tracks")
	var ranged_counts = {}
	var ranged = _actor([[[4, 1, -10, 2]], [[0, 0, 1], [4, 1, -10, 2]], [[0, 0, 2], [4, 1, -10, 2]], [[0, 0, 3], [4, 1, -10, 2]]])
	ranged.play(1)
	for tick_index in 200:
		_tick()
		ranged_counts[ranged.track_index] = true
	var ranged_tracks = ranged_counts.keys()
	ranged_tracks.sort()
	runner.assert_true(ranged_tracks == [1, 2], "SWITCH_TRACK mode 4 picks y + rand() % flags")
	_stage.sound_channel = EngineTestSupport.FakeSoundChannel.new()
	var silent = _actor([[[3, 1, -10]], [[0, 0, 1]]])
	silent.attach_sound("TEST:9")
	silent.play(0)
	_tick()
	runner.assert_true(_stage.sound_channel.played.is_empty(), "SWITCH_TRACK never plays sound")

func _test_attached_sound(runner: Node) -> void:
	var channel = EngineTestSupport.FakeSoundChannel.new()
	_stage.sound_channel = channel
	var idle_actor = _actor([[[1, 0, -11], [0, 0, 0], [0, 0, -1]]])
	idle_actor.attach_sound("TEST:9")
	idle_actor.show_still(0)
	_tick()
	runner.assert_true(channel.played.is_empty(), "PLAY_ATTACHED_SOUND does nothing unless the actor is playing")
	var actor = _actor([[[1, 0, -11], [0, 0, 0], [0, 0, 1], [0, 0, 2], [0, 0, -1]]])
	actor.attach_sound("TEST:9")
	actor.play(0)
	_tick()
	runner.assert_true(channel.played == [["TEST:9", TlcActor.ATTACHED_SOUND_PRIORITY]], "PLAY_ATTACHED_SOUND starts the attached sound at priority 10")
	_tick()
	runner.assert_true(actor.state == TlcActor.ActorState.PLAYING and actor.event_index == 3, "the actor keeps playing while the sound plays")
	channel.playing = false
	_tick()
	runner.assert_true(actor.state == TlcActor.ActorState.IDLE and actor.event_index == 0 and actor.is_active(), "when the sound ends the actor resets to event 0, idle and visible")
	var keep_playing = _actor([[[0, 0, -11], [0, 0, 0], [0, 0, 1], [0, 0, -1]]])
	keep_playing.attach_sound("TEST:9")
	keep_playing.play(0)
	channel.playing = false
	_tick()
	runner.assert_true(keep_playing.state == TlcActor.ActorState.PLAYING and keep_playing.event_index == 2, "an x of 0 plays the sound without the reset-on-silence rule")

func _test_yield(runner: Node) -> void:
	var actor = _actor([[[0, 0, 0], [0, 0, -12], [0, 0, 1], [0, 0, -1]]])
	actor.play(0)
	_tick()
	runner.assert_true(_cels(actor) == [[0, 0, 0]], "the cel before a yield draws")
	_tick()
	runner.assert_true(_cels(actor).is_empty() and actor.event_index == 2, "YIELD_TICK skips a tick without drawing, and a playing actor's last cel is erased")
	_tick()
	runner.assert_true(_cels(actor) == [[1, 0, 0]], "the actor draws again after the yield")

func _test_linked_actor(runner: Node) -> void:
	var other = _actor([[[0, 0, 5], [0, 0, -4], [0, 0, 6], [0, 0, 7], [0, 0, 7], [0, 0, 7], [0, 0, 7], [0, 0, -1]]])
	other.play(0)
	_tick(2)
	var actor = _actor([[[0, 0, -13], [0, 0, 0], [4, 6, -17], [0, 0, 1], [0, 0, -16], [0, 0, 2], [0, 0, -14], [0, 0, 3], [0, 0, -1]]])
	actor.link_to(other)
	actor.set_base_position(Vector2i(10, 20))
	actor.play(0)
	_tick()
	runner.assert_true(other.state == TlcActor.ActorState.PLAYING, "RESUME_LINKED resumes the linked actor, not self")
	_tick()
	runner.assert_true(other.base_position == Vector2i(14, 26) and actor.base_position == Vector2i(10, 20), "MOVE_LINKED places the linked actor at this base + (x, y)")
	_tick()
	runner.assert_true(other.state == TlcActor.ActorState.IDLE and other.event_index == 0 and actor.state == TlcActor.ActorState.PLAYING, "RESET_LINKED resets the linked actor to idle at event 0")
	_tick()
	runner.assert_true(other.state == TlcActor.ActorState.STOPPED and not other.is_active() and actor.is_active(), "HIDE_LINKED hides the linked actor")

func _test_no_operation_and_flag(runner: Node) -> void:
	var actor = _actor([[[0, 0, -15], [0, 0, -18], [0, 0, 0], [0, 0, -1]]])
	actor.play(0)
	_tick()
	runner.assert_true(_cels(actor) == [[0, 0, 0]] and actor.actor_flag == TlcActor.FLAG_SET_BY_OPCODE, "NO_OPERATION continues and SET_FLAG sets flag 2")

func _test_repeat(runner: Node) -> void:
	var actor = _actor([[[3, 0, -19], [1, 0, -7], [0, 0, 0], [0, 0, -20], [0, 0, 1], [0, 0, -1]]])
	actor.play(0)
	var trace: Array = []
	for tick_index in 4:
		_tick()
		trace.append(_cels(actor))
	runner.assert_true(trace == [[[0, 0, 0]], [[0, 0, 0]], [[0, 0, 0]], [[1, 0, 0]]], "SET_REPEAT_COUNT and REPEAT run the labelled block x times")

func _test_stop_sound(runner: Node) -> void:
	var channel = EngineTestSupport.FakeSoundChannel.new()
	channel.playing = true
	_stage.sound_channel = channel
	var actor = _actor([[[0, 0, -21], [0, 0, 0], [0, 0, -1]]])
	actor.play(0)
	_tick()
	runner.assert_true(channel.stop_count == 1 and not channel.playing, "STOP_SOUND stops the current sound")

func _test_screen_callback(runner: Node) -> void:
	var actor = _actor([[[3, 4, -1001, 5], [0, 0, 0], [0, 0, -1]]])
	var received: Array = []
	actor.screen_callback.connect(func(code, event): received.append([code, event.offset_x, event.offset_y, event.flags]))
	actor.play(0)
	_tick()
	runner.assert_true(received == [[-1001, 3, 4, 5]] and _cels(actor) == [[0, 0, 0]], "codes <= -500 emit screen_callback and continue in the same tick")

func _test_idle(runner: Node) -> void:
	var actor = _actor([[[0, 0, 0], [0, 0, 1], [0, 0, -1]], [[0, 0, 2], [0, 0, 3]]])
	actor.show_still(1)
	_tick(4)
	runner.assert_true(actor.state == TlcActor.ActorState.IDLE and actor.event_index == 0 and _cels(actor) == [[2, 0, 0]], "an idle actor shows its current frame and rewinds every tick")
	actor.resume()
	_tick()
	runner.assert_true(actor.state == TlcActor.ActorState.PLAYING and _cels(actor) == [[2, 0, 0]], "resume from idle plays from the shown frame")
	_tick()
	runner.assert_true(_cels(actor) == [[3, 0, 0]], "the resumed actor advances")
	actor.stop()
	_tick()
	runner.assert_true(_cels(actor).is_empty() and not actor.is_active() and actor.event_index == 0, "stop hides the actor and rewinds it")

func _test_command_guard(runner: Node) -> void:
	var actor = _actor([[[0, 0, -2]]])
	actor.play(0)
	_tick()
	runner.assert_true(not actor.is_active() and actor.state == TlcActor.ActorState.STOPPED, "a command loop is stopped after 1,000 commands in one tick")

func _test_cel_clipping(runner: Node) -> void:
	var actor = _actor([[[-1, 0, 0], [508, 0, 1], [509, 0, 2], [0, 0, -1]]])
	actor.play(0)
	_tick()
	var left = _cels(actor)
	_tick()
	var right_edge = _cels(actor)
	_tick()
	runner.assert_true(left.is_empty() and right_edge == [[1, 508, 0]] and _cels(actor).is_empty(), "cels starting left of x 0 or crossing x 512 are not drawn")

func _frame_track() -> Array:
	return [[0, 0, 0], [2, 0, -3], [1, 0, 1], [2, 0, 2], [0, 0, -12], [3, 0, 3], [0, 0, -1]]

func _trace(actor: TlcActor, count: int) -> Array:
	var trace: Array = []
	for tick_index in count:
		_tick()
		trace.append(_cels(actor))
	return trace

func _test_frame_range(runner: Node) -> void:
	var actor = _actor([_frame_track()])
	var finished_count = [0]
	actor.finished.connect(func(): finished_count[0] += 1)
	actor.play(0, 1, 3)
	var trace = _trace(actor, 2)
	runner.assert_true(trace == [[[1, 1, 0], [2, 2, 0]], []] and finished_count[0] == 0, "a frame range starts at its first frame and counts an empty tick as a frame")
	_tick()
	runner.assert_true(finished_count[0] == 1 and not actor.is_active(), "a frame range ends before its end frame")
	actor.play(0, 3)
	runner.assert_true(_trace(actor, 2) == [[[3, 3, 0]], []] and finished_count[0] == 2, "a first frame without an end frame plays to the end")
	actor.play(0, 4)
	runner.assert_true(_trace(actor, 1) == [[]] and finished_count[0] == 3, "a first frame outside the track finishes at once")
	actor.play(0)
	runner.assert_true(_trace(actor, 4) == [[[0, 0, 0]], [[1, 1, 0], [2, 2, 0]], [], [[3, 3, 0]]], "a later play without a range runs the whole track")
	var repeating = _actor([[[3, 0, -19], [1, 0, -7], [0, 0, 0], [0, 0, -20], [0, 0, 1], [0, 0, -1]]])
	repeating.play(0, 1)
	runner.assert_true(_trace(repeating, 3) == [[[0, 0, 0]], [[0, 0, 0]], [[1, 0, 0]]], "a range that skips a repeat label keeps the repeat count and target")

func _test_show_frame(runner: Node) -> void:
	var actor = _actor([_frame_track()])
	actor.show_frame(0, 1)
	runner.assert_true(_cels(actor) == [[2, 2, 0]] and actor.is_active(), "show_frame draws the front cel of the frame at once")
	_tick(3)
	runner.assert_true(_cels(actor) == [[2, 2, 0]], "later steps do not redraw or erase a shown frame")
	actor.show_frame(0, 2)
	runner.assert_true(_cels(actor).is_empty(), "an empty frame shows nothing")
	actor.show_frame(0, 3)
	actor.show_frame(0, 9)
	runner.assert_true(_cels(actor).is_empty(), "a frame outside the track shows nothing")

func _test_keep_last_frame(runner: Node) -> void:
	var actor = _actor([[[0, 0, 0], [0, 0, 1], [0, 0, -1]], [[0, 0, 2], [0, 0, -12], [0, 0, -1]]])
	var finished_count = [0]
	actor.finished.connect(func(): finished_count[0] += 1)
	actor.keeps_last_frame = true
	actor.play(0)
	_tick(4)
	runner.assert_true(_cels(actor) == [[1, 0, 0]] and finished_count[0] == 1 and actor.state == TlcActor.ActorState.STOPPED and actor.is_active(), "the last frame stays and finished is emitted once")
	actor.play(1)
	runner.assert_true(_trace(actor, 3) == [[[2, 0, 0]], [], []], "an empty last frame is kept as blank")
	actor.play(0, 0, 1)
	_tick(3)
	runner.assert_true(_cels(actor) == [[0, 0, 0]], "the last frame of a range stays")
	actor.stop()
	_tick()
	runner.assert_true(_cels(actor).is_empty() and not actor.is_active(), "stop still hides a kept frame")

func _test_cels_past_edges(runner: Node) -> void:
	_stage.draws_cels_past_edges = true
	var actor = _actor([[[-1, 0, 0], [509, 0, 1], [0, 0, -1]]])
	actor.play(0)
	runner.assert_true(_trace(actor, 2) == [[[0, -1, 0]], [[1, 509, 0]]], "cels past the left and right edges are drawn when the stage asks")

func _test_left_edge(runner: Node) -> void:
	var actor = _actor([[[0, 0, 0], [0, 0, -1]]])
	actor.set_base_position(Vector2i(-3, 0))
	actor.left_edge = 0
	actor.show_frame(0, 0)
	var sprite: Sprite2D = actor.get_child(0)
	var width = actor.sheet.cel_size(0).x
	runner.assert_true(_cels(actor) == [[0, -3, 0]] and sprite.position.x == 0.0 and sprite.region_rect.size.x == maxi(width - 3, 0), "nothing is drawn left of the left edge")
	actor.move_to(Vector2i(5, 0))
	runner.assert_true(sprite.visible and sprite.position.x == 5.0 and sprite.region_rect.size.x == width, "a cel right of the edge is whole again")
	actor.move_to(Vector2i(-width, 0))
	runner.assert_true(not sprite.visible, "a cel wholly left of the edge is hidden")

func _test_move_to(runner: Node) -> void:
	var actor = _actor([_frame_track()])
	actor.show_frame(0, 1)
	actor.move_to(Vector2i(10, 20))
	runner.assert_true(_cels(actor) == [[2, 12, 20]] and actor.get_child(0).position == Vector2(12, 20), "move_to moves the drawn cels at once")
	actor.play(0)
	_tick()
	actor.move_to(Vector2i(15, 25))
	runner.assert_true(_cels(actor) == [[0, 15, 25]], "move_to moves a playing actor's cels")
	_tick()
	runner.assert_true(_cels(actor) == [[1, 16, 25], [2, 17, 25]], "later frames draw from the new position")

func _test_restore_picture(runner: Node) -> void:
	var actor = _actor([[[1, 2, 5], [0, 0, 6], [0, 0, -1]]])
	var blank = actor.picture()
	actor.set_base_position(Vector2i(10, 10))
	actor.show_frame(0, 0)
	var saved = actor.picture()
	actor.set_base_position(Vector2i.ZERO)
	actor.play(0)
	_tick(2)
	actor.restore_picture(saved)
	_tick(2)
	runner.assert_true(_cels(actor) == [[5, 11, 12]] and actor.base_position == Vector2i(10, 10) and actor.is_active(), "a restored picture is what the actor showed before, and it stays")
	actor.restore_picture(blank)
	runner.assert_true(_cels(actor).is_empty() and not actor.is_active(), "an empty picture hides the actor")

func _test_equal_layer_order(runner: Node) -> void:
	_stage.newer_underneath_on_equal_layer = true
	var older = _actor([_frame_track()], 2)
	var newer = _actor([_frame_track()], 2)
	var lower = _actor([_frame_track()], 1)
	for actor in [older, newer, lower]:
		actor.play(0)
	_tick()
	runner.assert_true(_stage.active_actors() == [lower, newer, older], "the newer actor goes underneath on an equal layer")

func _test_default_end_clip_and_order(runner: Node) -> void:
	var older = _actor([[[0, 0, 0], [0, 0, -1]]], 2)
	var newer = _actor([[[-1, 0, 0], [0, 0, 1], [0, 0, -1]]], 2)
	older.play(0)
	newer.play(0)
	_tick()
	runner.assert_true(_stage.active_actors() == [older, newer] and _cels(newer).is_empty(), "by default the newer actor is on top and a cel past an edge is dropped")
	_tick()
	runner.assert_true(_cels(older).is_empty() and not older.is_active(), "by default the end clears the actor")

func _test_retail_banner(runner: Node) -> void:
	var pack = EngineTestSupport.retail_pack()
	if pack == null:
		return
	var stage = TlcStage.create(pack)
	var actor = stage.create_actor(BANNER_SHEET_KEY, 0)
	actor.play(0)
	var trace: Array = []
	for tick_index in 40:
		stage.step_actors()
		trace.append(EngineTestSupport.shown_cels(actor))
	var banner = [[BANNER_CEL, BANNER_POSITION.x, BANNER_POSITION.y]]
	runner.assert_true(trace[22] == [[22, 202, 161]] and trace[23].is_empty() and trace[24].is_empty(), "retail " + BANNER_SHEET_KEY + " plays its cels, then yields two blank ticks")
	runner.assert_true(trace[25] == banner and trace[39] == banner and actor.state == TlcActor.ActorState.HELD, "retail " + BANNER_SHEET_KEY + " holds the TLC banner cel at (15,159)")
	stage.free()
	pack.close()
