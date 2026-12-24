extends RefCounted

const PartOne = preload("res://testing/suites/rrf_board_measure_tests.gd")
const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const State = RrfBoardMeasureScreen.State

const SAVE_DIRECTORY = "user://test_rrf_board_measure_part_two/"
const SCREEN_NAME = "board_measure"
const OTHER_ACTIVITY = "missing_words"
const PLAYER_NAME = "Amy"
const SEED = 56
const CHANGE_TICKS = 3
const IDLE_TICKS = 500
const PUSH_TICKS = 42
const ROUND_CAP = 4

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PartOne.PACK_PATH):
		print("SKIP: no retail pack at " + PartOne.PACK_PATH)
		return
	for test_name in [
		"_test_first_visit", "_test_later_greeting", "_test_tips", "_test_help", "_test_rabbit", "_test_idle",
		"_test_project_done", "_test_leave_reward", "_test_hour_movie", "_test_completion", "_test_finale",
		"_test_overlays", "_test_board_exit", "_test_question", "_test_touch",
	]:
		var harness = _open(runner)
		call(test_name, runner, harness)
		harness.stop()

func _open(runner: Node) -> PartOne.Harness:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var harness = PartOne.Harness.new()
	harness.attach(runner, "rrf", ShellTestSupport.SharedPacks.open_path(PartOne.PACK_PATH), SAVE_DIRECTORY, RrfAssets.NATIVE_SIZE)
	harness.module = RrfModule.new()
	harness.start_module()
	harness.module.random_pick.random.seed = SEED
	harness.module.session.create_profile(PLAYER_NAME)
	harness.module.session.sign_in(PLAYER_NAME)
	return harness

func _enter(harness: PartOne.Harness, is_cut: bool = true) -> void:
	harness.module.session.clear_first_visit(SCREEN_NAME)
	harness.module.session.mark_hour_shown(12)
	harness.arrive(is_cut)

func _table(harness: PartOne.Harness) -> Dictionary:
	return harness.screen().words().table(RrfAssets.TABLE_BOARD_MEASURE)

func _texts(clips: Array) -> Array:
	return clips.map(func(clip): return str(clip))

func _count(harness: PartOne.Harness, activity: String, rounds: int) -> void:
	for ii in rounds:
		harness.module.session.count_round(activity)

func _ctrl_p(harness: PartOne.Harness) -> void:
	var chord = EngineTestSupport.key_press(KEY_P)
	chord.ctrl_pressed = true
	harness.module.flow.handle_input(chord)
	harness.step(CHANGE_TICKS)

func _ask(harness: PartOne.Harness) -> void:
	harness.module.ask_to_leave()
	harness.step(CHANGE_TICKS)

func _resume(harness: PartOne.Harness) -> void:
	harness.module.close_overlay_and_resume()
	harness.step(CHANGE_TICKS)

func _music_plays(harness: PartOne.Harness) -> bool:
	return harness.host.sound_pool.is_active(harness.screen().music_handle)

func _deliver_right(harness: PartOne.Harness) -> void:
	harness.wait()
	harness.deliver(harness.slot_of(true))

func _ordering(harness: PartOne.Harness) -> bool:
	return harness.speak_until(func(): return harness.state() == State.ORDERING)

func _end_movie(harness: PartOne.Harness) -> void:
	harness.module.flow.top_screen().handle_back()
	for ii in PartOne.TICK_LIMIT:
		if harness.module.flow.overlays().is_empty():
			return
		harness.step()

func _test_first_visit(runner: Node, harness: PartOne.Harness) -> void:
	harness.module.session.mark_hour_shown(12)
	harness.arrive(false)
	var table = _table(harness)
	var expected: Array = [str(table.gestures.arrive)] + _texts(table.first_visit.map(func(line): return line.clip))
	var requested = harness.talk().requested
	runner.assert_true(harness.state() == State.GREETING and requested == expected and expected.size() == 5, "gesture and four clips " + str(requested))
	var rabbit_lines = harness.talk().queue._items.filter(func(item): return item.character == harness.talk().rabbit)
	runner.assert_true(rabbit_lines.size() == 1 and harness.talk().queue._items[2].character == harness.talk().rabbit, "Rabbit speaks the second clip")
	for spot_name in ["building", "rabbit", "progress", "rack_0", "background"]:
		harness.click_spot(spot_name)
	harness.key(KEY_SPACE)
	_ctrl_p(harness)
	runner.assert_true(harness.state() == State.GREETING and harness.module.flow.overlays().is_empty() and harness.talk().requested == expected, "the first greeting is locked")
	_ask(harness)
	runner.assert_true(harness.module.is_asking(), "the question opens")
	_resume(harness)
	runner.assert_true(harness.state() == State.GREETING, "no goes on")
	for leave in [func(): harness.click_spot("exit"), func(): harness.key(KEY_ESCAPE)]:
		leave.call()
		harness.step(CHANGE_TICKS)
		runner.assert_true(harness.module.current_screen == "workshop" and harness.module.session.is_first_visit(SCREEN_NAME), "leaving early keeps the flag")
		harness.arrive(false)
	runner.assert_true(_ordering(harness), "then the Order")
	var saved = RrfSession.load_from(SAVE_DIRECTORY, harness.module.session.clock_table)
	saved.sign_in(PLAYER_NAME)
	runner.assert_true(not saved.is_first_visit(SCREEN_NAME), "the flag is cleared and saved")

func _test_later_greeting(runner: Node, harness: PartOne.Harness) -> void:
	var cuts = [func(): harness.click_spot("rabbit"), func(): harness.click_spot("progress"), func(): harness.click_spot("rack_0"), func(): harness.click_spot("background"), func(): harness.key(KEY_A), func(): _ctrl_p(harness)]
	for cut in cuts:
		_enter(harness, false)
		var greetings = _texts(_table(harness).greetings)
		var requested = harness.talk().requested
		runner.assert_true(harness.state() == State.GREETING and requested.size() == 2 and greetings.size() == 5 and greetings.has(requested[1]), "one of five")
		cut.call()
		harness.step(CHANGE_TICKS)
		runner.assert_true(harness.state() == State.ORDERING and harness.talk().requested.size() >= 4 and harness.effects().is_empty() and harness.module.flow.overlays().is_empty() and harness.rules().carried_board() == -1, "a cut starts the Order and does nothing else")

func _test_tips(runner: Node, harness: PartOne.Harness) -> void:
	harness.module.session.mark_hour_shown(12)
	harness.arrive(false)
	harness.wait()
	var tips: Array = _table(harness).tips
	harness.talk().requested.clear()
	harness.click_spot(harness.block_spot())
	runner.assert_true(harness.state() == State.BUSY and harness.talk().requested.slice(1) == _texts(tips[0]), "the name, then tip 1")
	harness.key(KEY_SPACE)
	harness.click_spot("rack_0")
	runner.assert_true(harness.state() == State.BUSY and harness.rules().boards()[0].blocks == 0, "a tip cannot be cut")
	harness.wait()
	var slot = harness.slot_of(true)
	harness.talk().requested.clear()
	harness.click_spot("rack_" + str(slot))
	var expected: Array = _texts(tips[1])
	if harness.rules().is_covered(slot):
		expected += _texts(tips[2])
	runner.assert_true(harness.state() == State.BUSY and harness.talk().requested == expected, "tip 2 at the first block")
	var said = harness.talk().requested.duplicate()
	while not harness.rules().is_covered(slot):
		harness.wait()
		harness.talk().requested.clear()
		harness.click_spot("rack_" + str(slot))
		said += harness.talk().requested
	runner.assert_true(said == _texts(tips[1]) + _texts(tips[2]), "tip 3 at the first covered board " + str(said))
	harness.wait()
	_enter(harness)
	harness.wait()
	harness.click_spot(harness.block_spot())
	runner.assert_true(harness.state() == State.SPEAKING, "no tips on later visits")
	harness.click_spot("rack_0")
	runner.assert_true(harness.state() == State.WAITING and harness.rules().boards()[0].blocks == 1, "and none for a block")

func _test_help(runner: Node, harness: PartOne.Harness) -> void:
	_enter(harness)
	harness.wait()
	var lines: Dictionary = _table(harness).help
	harness.talk().requested.clear()
	harness.click_spot("building")
	runner.assert_true(harness.state() == State.SPEAKING and harness.talk().requested == _texts(lines.empty), "help with empty hands")
	harness.click_spot("building")
	runner.assert_true(harness.state() == State.ORDERING, "then the Order")
	harness.wait()
	harness.click_spot(harness.block_spot())
	harness.talk().requested.clear()
	harness.click_spot("building")
	runner.assert_true(harness.talk().requested == _texts(lines.carrying), "help with a block")
	for level in [1, 2, 3]:
		_enter(harness)
		harness.wait()
		harness.rules().deal(level)
		harness.rack().show_boards(0)
		harness.click_spot(harness.block_spot())
		harness.click_spot("rack_0")
		harness.talk().requested.clear()
		harness.click_spot("building")
		var expected: Array = _texts(lines.stacked)
		if level > 1:
			expected.append(str(lines["level_" + str(level)]))
		runner.assert_true(harness.talk().requested == expected, "stacked help on level " + str(level))

func _test_rabbit(runner: Node, harness: PartOne.Harness) -> void:
	_enter(harness)
	harness.wait()
	harness.talk().requested.clear()
	harness.click_spot("rabbit")
	runner.assert_true(harness.state() == State.SPEAKING and harness.talk().requested == [str(_table(harness).rabbit_line)], "his line")
	harness.click_spot("rack_0")
	runner.assert_true(harness.rules().carried_board() == 0 and harness.state() == State.WAITING, "a cut click acts")
	harness.click_spot("rabbit")
	harness.key(KEY_A)
	runner.assert_true(harness.state() == State.WAITING and not harness.talk().is_speaking() and harness.rules().carried_board() == 0, "a key only cuts, the board stays")

func _test_idle(runner: Node, harness: PartOne.Harness) -> void:
	_enter(harness)
	runner.assert_true(harness.state() == State.ORDERING, "ordering")
	harness.wait()
	harness.key(KEY_SPACE)
	harness.step(IDLE_TICKS - 1)
	runner.assert_true(harness.state() == State.WAITING, "not yet")
	harness.talk().requested.clear()
	harness.step()
	runner.assert_true(harness.state() == State.SPEAKING and _texts(_table(harness).idle).has(harness.talk().requested[0]), "idle at tick 500")
	harness.key(KEY_SPACE)
	runner.assert_true(harness.state() == State.WAITING, "it can be cut")

func _test_project_done(runner: Node, harness: PartOne.Harness) -> void:
	for project in [0, 3]:
		_enter(harness)
		if project == 3:
			_count(harness, SCREEN_NAME, 2)
			harness.arrive()
		var table = _table(harness)
		var screen = harness.screen()
		harness.wait()
		screen.scene.built = 3
		harness.talk().requested.clear()
		harness.deliver(harness.slot_of(true))
		var requested = harness.talk().requested
		var gestures: Dictionary = table.gestures
		var expected = [str(gestures.turn), str(gestures.hammer), str(gestures.rabbit_out), str(gestures.rabbit_behind[project]), str(gestures.look), str(table.finished[project]), str(gestures.turn_back), str(table.rabbit_finished[project]), str(gestures.arrive)]
		var start = requested.find(str(gestures.turn))
		runner.assert_true(screen.scene.project == project and requested.slice(start, start + 9) == expected and requested.slice(-2) == [str(gestures.turn), str(gestures.hammer)], "Project done in order " + str(requested))
		var rabbit = harness.talk().rabbit
		var front = rabbit.part_actors[0]
		var front_layer = front.layer
		var actor = screen.scene.project_actor
		runner.assert_true(harness.speak_until(func(): return harness.effects().has(RrfAssets.BOARD_MEASURE_PUSH_SOUND)), "the push")
		var positions: Array = [actor.base_position.x]
		runner.assert_true(front.layer == front_layer - 20 and front.layer - screen.layer_base in [1, 2], "Rabbit is behind")
		for ii in PUSH_TICKS - 1:
			harness.step()
			positions.append(actor.base_position.x)
		var steps: Array = table.push_steps
		var total = 0
		var travelled: Array = []
		for ii in PUSH_TICKS:
			total += int(steps[ii % steps.size()])
			travelled.append(total)
		var left = actor.sheet.frame_front_cel(0, 4).offset_x
		runner.assert_true(positions == travelled and left + positions[-1] >= 640 and left + positions[-2] < 640, "past the edge after 42 ticks " + str(positions))
		harness.step()
		runner.assert_true(front.layer == front_layer, "Rabbit is in front again")
		var next = RrfBoardMeasureRules.project_for(harness.module.session.rounds(SCREEN_NAME), harness.module.session.finished_projects())
		var shows_next = func(): return screen.scene.built == 0 and screen.scene.project == next and actor.base_position == Vector2i.ZERO
		runner.assert_true(harness.speak_until(shows_next), "the second Build shows the next project")
		runner.assert_true(screen.scene.spark_keys.size() == 8 and screen.scene.spark_keys[6] == RrfAssets.BOARD_MEASURE_LAST_SPARK_SHEET, "eight sparks, the seventh the last kind")
		runner.assert_true(_ordering(harness), "then the Order")

func _test_leave_reward(runner: Node, harness: PartOne.Harness) -> void:
	_count(harness, OTHER_ACTIVITY, 3)
	harness.module.session.clear_first_visit(SCREEN_NAME)
	harness.arrive()
	harness.wait()
	harness.screen().scene.built = 3
	harness.deliver(harness.slot_of(true))
	harness.speak_until(func(): return harness.effects().has(RrfAssets.BOARD_MEASURE_PUSH_SOUND))
	harness.click_spot("exit")
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.current_screen == "workshop" and harness.module.flow.overlays().is_empty() and harness.module.session.rounds(SCREEN_NAME) == 1 and harness.module.session.due_hour() != 0, "the round is kept and no movie")

func _test_hour_movie(runner: Node, harness: PartOne.Harness) -> void:
	_count(harness, OTHER_ACTIVITY, 4)
	harness.module.session.clear_first_visit(SCREEN_NAME)
	harness.arrive()
	_deliver_right(harness)
	runner.assert_true(harness.speak_until(func(): return harness.module.flow.top_screen() is RrfHourMovie), "the movie")
	_end_movie(harness)
	runner.assert_true(harness.state() == State.ORDERING and _music_plays(harness) and harness.module.session.due_hour() == 0 and not harness.module.cursors.is_hidden, "then the Order and the music")

func _test_completion(runner: Node, harness: PartOne.Harness) -> void:
	_count(harness, SCREEN_NAME, ROUND_CAP - 1)
	_enter(harness)
	for is_complete in [false, true, true]:
		harness.wait()
		if not is_complete:
			harness.screen().scene.built = 0
		elif harness.module.session.rounds(SCREEN_NAME) < ROUND_CAP:
			_count(harness, SCREEN_NAME, 1)
		harness.talk().requested.clear()
		harness.deliver(harness.slot_of(true))
		runner.assert_true(_ordering(harness), "next")
		var requested = harness.talk().requested
		runner.assert_true(requested.has("5010") == is_complete and requested.has("5011") == is_complete, "completion sounds " + str(requested))

func _test_finale(runner: Node, harness: PartOne.Harness) -> void:
	for rule in harness.module.session.clock_table.activities:
		_count(harness, rule.activity, int(rule.rounds) - (1 if rule.activity == SCREEN_NAME else 0))
	harness.module.session.mark_hour_shown(11)
	harness.module.session.clear_first_visit(SCREEN_NAME)
	harness.arrive()
	harness.wait()
	harness.screen().scene.built = 3
	harness.deliver(harness.slot_of(true))
	var talk = harness.talk()
	runner.assert_true(harness.speak_until(func(): return harness.module.flow.top_screen() is RrfHourMovie), "the last movie")
	_end_movie(harness)
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.current_screen == "finale" and not talk.requested.has("5010"), "to the finale without sounds")

func _test_overlays(runner: Node, harness: PartOne.Harness) -> void:
	_enter(harness)
	_ctrl_p(harness)
	runner.assert_true(harness.module.flow.overlays().is_empty(), "no board while ordering")
	harness.wait()
	harness.click_spot("rack_0")
	for way in ["board", "question", "speaking"]:
		match way:
			"board":
				_ctrl_p(harness)
			"question":
				_ask(harness)
			"speaking":
				harness.click_spot("rabbit")
				_ctrl_p(harness)
		runner.assert_true(not harness.module.flow.overlays().is_empty() and not _music_plays(harness) and not harness.rack().is_shown(0), way + " hides the board and stops the music")
		_resume(harness)
		runner.assert_true(harness.rules().carried_board() == 0 and harness.rack().is_shown(0) and _music_plays(harness) and harness.module.cursors.is_hidden and harness.state() == State.WAITING, way + " keeps everything")
	harness.click_spot("rack_0")
	harness.click_spot(harness.block_spot())
	harness.wait()
	var unit = harness.rules().unit()
	_ask(harness)
	runner.assert_true(not harness.screen().hand.block_actors[unit].visible, "the block is hidden")
	_resume(harness)
	runner.assert_true(harness.screen().hand.block_actors[unit].visible and harness.rules().has_block(), "and back")

func _test_board_exit(runner: Node, harness: PartOne.Harness) -> void:
	for choice in [RrfOptionsRules.Result.RETURN, RrfOptionsRules.Result.SIGN_IN]:
		_enter(harness)
		harness.wait()
		_ctrl_p(harness)
		(harness.module.flow.top_screen() as RrfOptionsBoard)._finish(choice)
		harness.step(CHANGE_TICKS)
		if choice == RrfOptionsRules.Result.SIGN_IN:
			runner.assert_true(harness.module.current_screen == "sign_in", "sign in")
		else:
			runner.assert_true(harness.module.current_screen == "travel" and harness.module.trip.destination == "hub", "the return movie")
			harness.module.flow.base_screen().skip()
			harness.step(CHANGE_TICKS)
	_enter(harness)
	harness.wait()
	_ask(harness)
	harness.key(KEY_Y)
	harness.finish_voices()
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.exit_count == 1, "yes quits")

func _test_question(runner: Node, harness: PartOne.Harness) -> void:
	var stages = {
		"greeting": func(): return harness.state() == State.GREETING,
		"order": func(): return harness.state() == State.ORDERING,
		"wrong board": func():
			harness.wait()
			harness.deliver(harness.slot_of(false))
			return harness.state() == State.BUSY,
		"build": func():
			_deliver_right(harness)
			return harness.state() == State.BUILDING,
		"push": func():
			harness.wait()
			harness.screen().scene.built = 3
			harness.deliver(harness.slot_of(true))
			return harness.speak_until(func(): return harness.screen().scene.project_actor.base_position.x > 0),
	}
	for stage_name in stages:
		_enter(harness, stage_name != "greeting")
		runner.assert_true(stages[stage_name].call(), stage_name + " is reached")
		_ask(harness)
		_resume(harness)
		runner.assert_true(harness.wait(), "no goes on from " + stage_name)
	harness.module.session.mark_hour_shown(12)
	harness.module.session.create_profile("Bo")
	harness.module.session.sign_in("Bo")
	harness.arrive(false)
	harness.wait()
	harness.click_spot(harness.block_spot())
	_ask(harness)
	_resume(harness)
	runner.assert_true(harness.wait() and harness.rules().has_block(), "no goes on from a tip")

func _test_touch(runner: Node, harness: PartOne.Harness) -> void:
	_enter(harness)
	harness.wait()
	harness.screen().scene.built = 3
	harness.deliver(harness.slot_of(true))
	_ordering(harness)
	harness.wait()
	for pressed in [true, false]:
		var event = EngineTestSupport.mouse_press(harness.point_of("progress"))
		event.pressed = pressed
		event.device = InputEvent.DEVICE_ID_EMULATION
		harness.module.flow.handle_input(event)
	harness.step(CHANGE_TICKS)
	var picture = harness.module.flow.top_screen() as RrfProgressPicture
	runner.assert_true(picture != null and picture.marks.drawn.filter(func(mark): return mark.activity == SCREEN_NAME).size() == 1, "the new mark")
	if picture == null:
		return
	harness.module.close_overlay(func(): harness.module.flow.top_screen().picture_closed())
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.state() == State.WAITING and _music_plays(harness), "back to waiting")
