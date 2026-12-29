extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const EngineTextTests = preload("res://testing/suites/engine_text_tests.gd")
const ErrorCounter = preload("res://testing/suites/error_counter.gd")
const CYCLE_COUNT = 1000
const AUDIO_CLEANUP_FRAMES = 5
const LOOPING_TRACK = [[[0, 0, 0], [0, 0, 1], [0, 0, -2]]]
const HOLDING_TRACKS = [[[-1, -1, -4], [0, 0, 0], [0, 0, -2]], [[-1, -1, -4], [0, 0, 1], [0, 0, -2]]]

class RecordingScreen:
	extends TlcScreen

	var events: Array
	var title = ""
	var leaves_on_advance = false

	func _init(screen_title: String, shared_events: Array) -> void:
		title = screen_title
		events = shared_events

	func enter() -> void:
		events.append(title + " enter")
		hotspots.add_rect(title, Rect2i(0, 0, 100, 100))

	func exit() -> void:
		events.append(title + " exit")

	func on_tick() -> void:
		events.append(title + " tick")

	func on_advance(milliseconds: int) -> void:
		events.append(title + " advance " + str(milliseconds))
		if leaves_on_advance:
			flow.pop_overlay()

	func on_hotspot(spot_name: String) -> void:
		events.append(title + " hotspot " + spot_name)

	func on_key(keycode: Key) -> void:
		events.append(title + " key " + OS.get_keycode_string(keycode))

class CutsceneScreen:
	extends TlcScreen

	var steps: Array
	var actor: TlcActor
	var font: TlcBitmapFont

	func _init(shared_steps: Array, screen_font: TlcBitmapFont) -> void:
		steps = shared_steps
		font = screen_font

	func enter() -> void:
		actor = TlcActor.new()
		actor.load_sheet(EngineTestSupport.synthetic_sheet(LOOPING_TRACK))
		add_actor(actor, 1)
		actor.play(0)
		add_text_label(TlcTextLabel.create(font, "AB", 3, Vector2i(10, 10)))
		hotspots.add_actor_bounds("actor", actor)
		_play_cutscene()

	func _play_cutscene() -> void:
		steps.append("started")
		await sequence.wait_ticks(3)
		steps.append("after wait " + str(sequence.is_cancelled()))
		var said = await sequence.say("speech", 5)
		steps.append("said " + str(said))
		await sequence.until_held(actor)
		steps.append("held")

var _events: Array = []

func run(runner: Node) -> void:
	await _test_lifecycle(runner)
	await _test_exit_mid_sequence(runner)
	await _test_overlay_input(runner)
	await _test_overlay_ticks(runner)
	await _test_overlay_time(runner)
	await _test_overlay_layers(runner)
	await _test_script_starts_after_first_step(runner)
	await _test_reentrant_goto(runner)
	await _test_sequence_steps(runner)
	await _test_goto_cycles(runner)

func _flow(runner: Node) -> Array:
	var clock = TlcClock.new()
	var stage = EngineTestSupport.synthetic_stage()
	var channel = TlcSoundChannel.new()
	channel.register_stream("speech", EngineTestSupport.tone(EngineTestSupport.FIXTURE_TONE_LONG))
	stage.sound_channel = channel
	stage.attach_clock(clock)
	var flow = TlcScreenFlow.create(stage, clock)
	runner.add_child(clock)
	runner.add_child(channel)
	runner.add_child(stage)
	stage.add_child(flow)
	return [flow, stage, clock, channel]

func _free_flow(runner: Node, parts: Array) -> void:
	var flow: TlcScreenFlow = parts[0]
	flow.close_all()
	parts[3].stop()
	await EngineTestSupport.wait_frames(runner, AUDIO_CLEANUP_FRAMES)
	for part in [parts[1], parts[2], parts[3]]:
		runner.remove_child(part)
		part.free()

func _test_lifecycle(runner: Node) -> void:
	var parts = _flow(runner)
	var flow: TlcScreenFlow = parts[0]
	var clock: TlcClock = parts[2]
	_events.clear()
	flow.goto(RecordingScreen.new("first", _events))
	clock.step_ticks(1)
	flow.goto(RecordingScreen.new("second", _events))
	clock.step_ticks(1)
	runner.assert_true(_events == ["first enter", "first tick", "first exit", "second enter", "second tick"], "goto exits the old screen before entering the new one, and ticks reach the active screen")
	runner.assert_true(flow.get_child_count() == 1 and flow.base_screen().title == "second", "the flow keeps only the active screen")
	await _free_flow(runner, parts)

func _test_exit_mid_sequence(runner: Node) -> void:
	var parts = _flow(runner)
	var flow: TlcScreenFlow = parts[0]
	var stage: TlcStage = parts[1]
	var clock: TlcClock = parts[2]
	var channel: TlcSoundChannel = parts[3]
	var steps: Array = []
	var counter = ErrorCounter.new()
	OS.add_logger(counter)
	var screen = CutsceneScreen.new(steps, EngineTextTests.synthetic_font())
	flow.goto(screen)
	var sequence = screen.sequence
	clock.step_ticks(4)
	runner.assert_true(steps == ["started", "after wait false"] and channel.current_key() == "speech", "the cutscene reaches its say step")
	flow.goto(RecordingScreen.new("next", []))
	clock.step_ticks(5)
	OS.remove_logger(counter)
	runner.assert_true(steps == ["started", "after wait false", "said false", "held"], "exiting cancels the pending step and every later step returns without waiting")
	runner.assert_true(sequence.is_cancelled() and sequence.pending_step_count() == 0 and channel.current_key() == "speech", "cancelled steps start nothing new")
	runner.assert_true(stage.actors().is_empty() and stage.text_layer.get_child_count() == 0, "the exited screen's actors and text are released")
	runner.assert_true(counter.error_count == 0, "exiting mid-sequence logs no errors (" + str(counter.messages) + ")")
	await _free_flow(runner, parts)

func _test_overlay_input(runner: Node) -> void:
	var parts = _flow(runner)
	var flow: TlcScreenFlow = parts[0]
	_events.clear()
	flow.goto(RecordingScreen.new("base", _events))
	flow.push_overlay(RecordingScreen.new("panel", _events))
	_events.clear()
	flow.handle_input(EngineTestSupport.mouse_press(Vector2(5, 5)))
	flow.handle_input(EngineTestSupport.key_press(KEY_ESCAPE))
	runner.assert_true(_events == ["panel hotspot panel", "panel key Escape"], "with an overlay open, clicks and keys reach only the top overlay")
	flow.pop_overlay()
	flow.handle_input(EngineTestSupport.mouse_press(Vector2(5, 5)))
	runner.assert_true(_events == ["panel hotspot panel", "panel key Escape", "panel exit", "base hotspot base"], "popping the overlay returns input to the base screen")
	await _free_flow(runner, parts)

func _test_overlay_ticks(runner: Node) -> void:
	var parts = _flow(runner)
	var flow: TlcScreenFlow = parts[0]
	var clock: TlcClock = parts[2]
	_events.clear()
	var base = RecordingScreen.new("base", _events)
	flow.goto(base)
	var actor = TlcActor.new()
	actor.load_sheet(EngineTestSupport.synthetic_sheet(LOOPING_TRACK))
	base.add_actor(actor, 0)
	actor.play(0)
	flow.push_overlay(RecordingScreen.new("panel", _events))
	_events.clear()
	clock.step_ticks(1)
	runner.assert_true(_events == ["base tick", "panel tick"] and EngineTestSupport.shown_cels(actor) == [[0, 0, 0]], "by default the base screen keeps ticking and animating under an overlay")
	var freezing = RecordingScreen.new("dialog", _events)
	freezing.freezes_screens_below = true
	flow.push_overlay(freezing)
	_events.clear()
	clock.step_ticks(2)
	runner.assert_true(_events == ["dialog tick", "dialog tick"] and EngineTestSupport.shown_cels(actor) == [[0, 0, 0]] and actor.frozen, "an overlay that freezes the screens below stops their ticks and actors")
	flow.pop_overlay()
	_events.clear()
	clock.step_ticks(1)
	runner.assert_true(_events == ["base tick", "panel tick"] and EngineTestSupport.shown_cels(actor) == [[1, 0, 0]] and not actor.frozen, "closing the freezing overlay resumes the screens below where they stopped")
	await _free_flow(runner, parts)

func _test_overlay_time(runner: Node) -> void:
	var parts = _flow(runner)
	var flow: TlcScreenFlow = parts[0]
	var clock: TlcClock = parts[2]
	clock.set_process(false)
	flow.goto(RecordingScreen.new("base", _events))
	var freezing = RecordingScreen.new("dialog", _events)
	freezing.freezes_screens_below = true
	flow.push_overlay(freezing)
	_events.clear()
	clock.advance(0.016)
	runner.assert_true(_events == ["dialog advance 16"], "a screen under a freezing overlay gets no time")
	freezing.leaves_on_advance = true
	_events.clear()
	clock.advance(0.016)
	clock.advance(0.017)
	runner.assert_true(_events == ["dialog advance 16", "dialog exit", "base advance 17"], "a screen may leave while it is given time")
	await _free_flow(runner, parts)

func _test_overlay_layers(runner: Node) -> void:
	var parts = _flow(runner)
	var flow: TlcScreenFlow = parts[0]
	var stage: TlcStage = parts[1]
	var base = RecordingScreen.new("base", [])
	flow.goto(base)
	var base_actor = TlcActor.new()
	base_actor.load_sheet(EngineTestSupport.synthetic_sheet(LOOPING_TRACK))
	base.add_actor(base_actor, 50)
	var overlay = RecordingScreen.new("panel", [])
	flow.push_overlay(overlay)
	var overlay_actor = TlcActor.new()
	overlay_actor.load_sheet(EngineTestSupport.synthetic_sheet(HOLDING_TRACKS))
	overlay.add_actor(overlay_actor, 5)
	runner.assert_true(base.layer_base == 0 and overlay.layer_base == TlcScreenFlow.OVERLAY_LAYER_STRIDE and base_actor.layer == 50 and overlay_actor.layer == TlcScreenFlow.OVERLAY_LAYER_STRIDE + 5, "overlay actors are layered above every actor of the screens below")
	base_actor.play(0)
	overlay_actor.play(0)
	var base_label = base.add_text_label(TlcTextLabel.create(EngineTextTests.synthetic_font(), "AB", 3, Vector2i(10, 10)))
	var overlay_label = overlay.add_text_label(TlcTextLabel.create(EngineTextTests.synthetic_font(), "AB", 3, Vector2i(10, 10)))
	var dialog = RecordingScreen.new("dialog", [])
	flow.push_overlay(dialog)
	var dialog_actor = TlcActor.new()
	dialog_actor.load_sheet(EngineTestSupport.synthetic_sheet(HOLDING_TRACKS))
	dialog.add_actor(dialog_actor, 5)
	dialog_actor.play(0)
	var depths = [base_actor, base_label, overlay_actor, overlay_label, dialog_actor].map(_depth)
	var sorted_depths = depths.duplicate()
	sorted_depths.sort()
	runner.assert_true(depths == sorted_depths and depths[1] < depths[2] and depths[3] < depths[4], "an overlay covers the text of every screen below it " + str(depths))
	flow.pop_overlay()
	stage.step_actors()
	overlay_actor.select_track(1)
	stage.step_actors()
	runner.assert_true(overlay_actor.track_index == 1 and overlay_actor.state == TlcActor.ActorState.HELD and EngineTestSupport.shown_cels(overlay_actor) == [[1, 0, 0]], "select_track changes the track without changing the actor state " + str(EngineTestSupport.shown_cels(overlay_actor)))
	overlay.release_actor(overlay_actor)
	runner.assert_true(not is_instance_valid(overlay_actor) and overlay.actors().is_empty() and stage.actors().has(base_actor), "release_actor frees one actor and keeps the others")
	await _free_flow(runner, parts)

func _depth(node: Node2D) -> int:
	var parent = node.get_parent() as Node2D
	return node.z_index + (_depth(parent) if parent != null else 0)

class ScriptedScreen:
	extends TlcScreen

	var actor: TlcActor

	func enter() -> void:
		actor = TlcActor.new()
		actor.load_sheet(EngineTestSupport.synthetic_sheet(HOLDING_TRACKS))
		add_actor(actor, 0)
		actor.play(0)
		start_script(_script)

	func _script() -> void:
		actor.resume()

func _test_script_starts_after_first_step(runner: Node) -> void:
	var parts = _flow(runner)
	var flow: TlcScreenFlow = parts[0]
	var clock: TlcClock = parts[2]
	var screen = ScriptedScreen.new()
	flow.goto(screen)
	runner.assert_true(screen.actor.state == TlcActor.ActorState.PLAYING, "an actor played in enter has not stepped yet")
	clock.step_ticks(1)
	runner.assert_true(screen.actor.state == TlcActor.ActorState.PLAYING, "a script started in enter runs on the first tick, after the actor reached its opening hold, so its resume is not lost")
	clock.step_ticks(1)
	runner.assert_true(EngineTestSupport.shown_cels(screen.actor) == [[0, 0, 0]] and screen.actor.state == TlcActor.ActorState.HELD and screen.actor.event_index == 0, "the resumed actor moves past its opening hold")
	await _free_flow(runner, parts)

class GotoOnExitScreen:
	extends TlcScreen

	var target: TlcScreen

	func enter() -> void:
		_wait_then_leave()

	func _wait_then_leave() -> void:
		await sequence.wait_ticks(100)
		flow.goto(target)

func _test_reentrant_goto(runner: Node) -> void:
	var parts = _flow(runner)
	var flow: TlcScreenFlow = parts[0]
	_events.clear()
	var leaving = GotoOnExitScreen.new()
	leaving.target = RecordingScreen.new("fallback", _events)
	flow.goto(leaving)
	flow.goto(RecordingScreen.new("chosen", _events))
	runner.assert_true(_events == ["chosen enter", "chosen exit", "fallback enter"] and flow.base_screen().title == "fallback", "a goto made while a transition runs is applied after it, never in the middle")
	await _free_flow(runner, parts)

func _test_sequence_steps(runner: Node) -> void:
	var parts = _flow(runner)
	var clock: TlcClock = parts[2]
	var channel: TlcSoundChannel = parts[3]
	var stage: TlcStage = parts[1]
	var sequence = TlcSequence.create(clock, channel)
	var results: Array = []
	var waiting = func():
		await sequence.wait_ms(250)
		results.append("ms " + str(clock.tick_count))
		await sequence.wait_ticks(2)
		results.append("ticks " + str(clock.tick_count))
	waiting.call()
	clock.step_ticks(5)
	runner.assert_true(results == ["ms 3", "ticks 5"], "wait_ms rounds up to whole 100 ms ticks and wait_ticks counts ticks")
	var actor = EngineTestSupport.synthetic_actor(stage, [[[0, 0, 0], [0, 0, -4], [0, 0, 1], [0, 0, 2], [0, 0, -1]]])
	results.clear()
	var watching = func():
		await sequence.until_held(actor)
		results.append("held")
		actor.resume()
		await sequence.until_finished(actor)
		results.append("finished")
	actor.play(0)
	watching.call()
	clock.step_ticks(1)
	runner.assert_true(results.is_empty(), "until_held waits for the hold")
	clock.step_ticks(1)
	runner.assert_true(results == ["held"], "until_held resumes when the actor holds")
	clock.step_ticks(3)
	runner.assert_true(results == ["held", "finished"], "until_finished resumes when the actor ends")
	results.clear()
	channel.play("speech", 1)
	var idle = func():
		await sequence.until_sound_idle()
		results.append("idle")
	idle.call()
	channel.register_stream("other", EngineTestSupport.tone(EngineTestSupport.FIXTURE_TONE_LONG))
	channel.play("other", 2)
	runner.assert_true(results.is_empty(), "until_sound_idle keeps waiting when a cut sound is replaced")
	channel.notify_playback_finished()
	clock.step_ticks(1)
	runner.assert_true(results == ["idle"], "until_sound_idle resumes on the first tick the channel is silent")
	await _free_flow(runner, parts)

func _test_goto_cycles(runner: Node) -> void:
	var parts = _flow(runner)
	var flow: TlcScreenFlow = parts[0]
	var stage: TlcStage = parts[1]
	var clock: TlcClock = parts[2]
	var font = EngineTextTests.synthetic_font()
	var baseline_orphans = Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	var baseline_nodes = Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	var counter = ErrorCounter.new()
	OS.add_logger(counter)
	for cycle_index in CYCLE_COUNT:
		flow.goto(CutsceneScreen.new([], font))
		if cycle_index % 2 == 0:
			flow.push_overlay(RecordingScreen.new("panel", []))
		clock.step_ticks(1)
	flow.close_all()
	OS.remove_logger(counter)
	var orphans = Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	var nodes = Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	runner.assert_true(orphans == baseline_orphans and nodes == baseline_nodes, "1000 goto/exit cycles leave no orphan or extra nodes (orphans " + str(orphans) + " vs " + str(baseline_orphans) + ", nodes " + str(nodes) + " vs " + str(baseline_nodes) + ")")
	runner.assert_true(stage.actors().is_empty() and stage.actor_layer.get_child_count() == 0 and flow.get_child_count() == 0, "the stage holds no leftover actors or screens")
	runner.assert_true(counter.error_count == 0, "the cycles log no errors (" + str(counter.error_count) + ")")
	await _free_flow(runner, parts)
