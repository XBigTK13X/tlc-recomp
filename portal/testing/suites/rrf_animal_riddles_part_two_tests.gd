extends RefCounted

const PartOne = preload("res://testing/suites/rrf_animal_riddles_tests.gd")
const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const State = RrfAnimalRiddlesScreen.State

const SAVE_DIRECTORY = "user://test_rrf_animal_riddles_part_two/"
const SCREEN_NAME = "animal_riddles"
const OTHER_ACTIVITY = "missing_words"
const PLAYER_NAME = "Amy"
const SEED = 53
const CHANGE_TICKS = 3
const IDLE_TICKS = 500
const ROUND_CAP = 8
const LOG_MOVES = 21
const LOG_STEP = 24
const SHOW_INTERVAL = 5
const HOLLOWS = [228, 333, 438, 543]

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PartOne.PACK_PATH):
		print("SKIP: no retail pack at " + PartOne.PACK_PATH)
		return
	for test_name in [
		"_test_first_visit", "_test_later_greeting", "_test_button_show", "_test_babs", "_test_idle", "_test_reward",
		"_test_leave_reward", "_test_hour_movie", "_test_completion", "_test_finale", "_test_overlays", "_test_board_exit",
		"_test_question", "_test_touch", "_test_reward_click",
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
	return harness.screen().words().table(RrfAssets.TABLE_ANIMAL_RIDDLES)

func _count(harness: PartOne.Harness, activity: String, rounds: int) -> void:
	for ii in rounds:
		harness.module.session.count_round(activity)

func _ctrl_p(harness: PartOne.Harness) -> void:
	var chord = EngineTestSupport.key_press(KEY_P)
	chord.ctrl_pressed = true
	harness.module.flow.handle_input(chord)
	harness.step(CHANGE_TICKS)

func _fill_log(harness: PartOne.Harness) -> void:
	harness.clear_lines()
	var column = 0
	var animals = harness.machine().animals()
	for place in animals.size():
		if animals[place].fits:
			harness.park(place, RrfAnimalRiddlesAnimal.LOG_LINE, HOLLOWS[column])
			column += 1

func _to_reward(harness: PartOne.Harness) -> bool:
	if not harness.wait():
		return false
	_fill_log(harness)
	harness.step()
	return harness.state() == State.SOLVED

func _end_movie(harness: PartOne.Harness) -> void:
	harness.module.flow.top_screen().handle_back()
	for ii in PartOne.TICK_LIMIT:
		if harness.module.flow.overlays().is_empty():
			return
		harness.step()

func _loop_plays(harness: PartOne.Harness) -> bool:
	return harness.playing_keys().has(RrfAssets.ANIMAL_RIDDLES_LOOP_SOUND)

func _resume(harness: PartOne.Harness) -> void:
	harness.module.close_overlay_and_resume()
	harness.step(CHANGE_TICKS)

func _ask(harness: PartOne.Harness) -> void:
	harness.module.ask_to_leave()
	harness.step(CHANGE_TICKS)

func _test_first_visit(runner: Node, harness: PartOne.Harness) -> void:
	harness.module.session.mark_hour_shown(12)
	harness.arrive(false)
	var table = _table(harness)
	var screen = harness.screen()
	var expected: Array = table.first_visit.map(func(clip): return str(clip))
	expected.append_array(table.button_help.map(func(clip): return str(clip)))
	runner.assert_true(screen.state == State.GREETING and screen.is_first_greeting and harness.talk().requested == expected and expected.size() == 6, "six clips in order")
	var queue = harness.talk().queue
	var speakers = queue._items.map(func(item): return "show" if item is RrfQueueAction else ("voice" if item.character == null else "babs"))
	runner.assert_true(speakers == ["babs", "voice", "babs", "voice", "babs", "show", "babs"], "speakers " + str(speakers))
	harness.speak_step()
	runner.assert_true(harness.talk().babs.pose == 0, "Babs is still for the voice")
	for spot_name in ["babs", "button_0", "progress", "background"]:
		harness.click_spot(spot_name)
	harness.key(KEY_SPACE)
	_ctrl_p(harness)
	runner.assert_true(screen.state == State.GREETING and harness.module.flow.overlays().is_empty() and harness.talk().requested == expected, "the first greeting is locked")
	_ask(harness)
	runner.assert_true(harness.module.is_asking(), "the question opens")
	_resume(harness)
	runner.assert_true(screen.state == State.GREETING, "no goes on")
	for leave in [func(): harness.click_spot("exit"), func(): harness.key(KEY_ESCAPE)]:
		leave.call()
		harness.step(CHANGE_TICKS)
		runner.assert_true(harness.module.current_screen == "workshop" and harness.module.session.is_first_visit(SCREEN_NAME), "leaving early keeps the flag")
		harness.arrive(false)
	runner.assert_true(harness.speak_until(func(): return harness.state() == State.TELLING), "then the riddle")
	var saved = RrfSession.load_from(SAVE_DIRECTORY, harness.module.session.clock_table)
	saved.sign_in(PLAYER_NAME)
	runner.assert_true(not saved.is_first_visit(SCREEN_NAME), "the flag is cleared and saved")

func _test_later_greeting(runner: Node, harness: PartOne.Harness) -> void:
	var cuts = [func(): harness.button(0), func(): harness.click_spot("babs"), func(): harness.click_spot("progress"), func(): harness.key(KEY_A), func(): _ctrl_p(harness)]
	for cut in cuts:
		_enter(harness, false)
		var greeting = str(_table(harness).greeting)
		runner.assert_true(harness.state() == State.GREETING and harness.talk().requested == [greeting], "one clip")
		harness.effects().clear()
		cut.call()
		harness.step(CHANGE_TICKS)
		runner.assert_true(harness.state() == State.TELLING and not harness.talk().requested.has(greeting) and harness.effects().is_empty() and harness.module.flow.overlays().is_empty() and harness.board().text_block != null, "a cut starts the riddle and does nothing else")

func _test_button_show(runner: Node, harness: PartOne.Harness) -> void:
	harness.module.session.mark_hour_shown(12)
	harness.arrive(false)
	var board = harness.board()
	runner.assert_true(harness.speak_until(func(): return board.is_button_down()), "the show starts")
	var presses: Array = [[0, board.pressed_button]]
	for tick in range(1, SHOW_INTERVAL * 4):
		harness.step()
		if board.is_button_down():
			presses.append([tick, board.pressed_button])
	runner.assert_true(presses == [[0, 0], [5, 1], [10, 2], [15, 3]], "buttons in turn " + str(presses))
	runner.assert_true(harness.effects().count(RrfAssets.ANIMAL_RIDDLES_BUTTON_SOUND) == 4 and board.flap_frames.all(func(frame): return frame == -1), "clicks and no flaps")

func _test_babs(runner: Node, harness: PartOne.Harness) -> void:
	_enter(harness)
	harness.wait()
	var seen = {}
	for ii in 6:
		harness.talk().requested.clear()
		harness.click_spot("babs")
		var kind = "help" if harness.talk().requested[0] == str(_table(harness).button_help[0]) else "riddle"
		seen[kind] = true
		runner.assert_true(harness.state() == State.SPEAKING, "Babs speaks")
		harness.key(KEY_SPACE)
		runner.assert_true(harness.state() == State.WAITING and not harness.talk().is_speaking(), "a key only cuts")
	runner.assert_true(seen.size() == 2, "riddle or button help")
	harness.clear_lines()
	harness.click_spot("babs")
	harness.effects().clear()
	harness.button(1)
	runner.assert_true(harness.state() == State.WAITING and not harness.talk().is_speaking() and harness.effects().has(RrfAssets.ANIMAL_RIDDLES_BUTTON_SOUND), "a button cuts and acts")
	harness.throw_to_log(0, true, 0)
	var queued = harness.talk().queue._items.size()
	harness.click_spot("babs")
	runner.assert_true(queued > 0 and harness.talk().queue._items.size() > queued and harness.state() == State.SPEAKING, "behind the name")

func _test_idle(runner: Node, harness: PartOne.Harness) -> void:
	_enter(harness)
	harness.step(IDLE_TICKS)
	runner.assert_true(harness.state() != State.SPEAKING, "none outside waiting")
	harness.wait()
	harness.key(KEY_SPACE)
	harness.step(IDLE_TICKS - 1)
	runner.assert_true(harness.state() == State.WAITING, "not yet")
	var table = _table(harness)
	var variants = {}
	for ii in 9:
		harness.talk().requested.clear()
		harness.step(1 if ii == 0 else IDLE_TICKS)
		var requested = harness.talk().requested
		runner.assert_true(harness.state() == State.SPEAKING and not requested.is_empty(), "idle " + str(ii))
		variants[str(requested)] = requested.size()
		harness.key(KEY_SPACE)
		runner.assert_true(harness.state() == State.WAITING, "it can be cut")
	var sizes = variants.values()
	sizes.sort()
	runner.assert_true(table.idle.size() == 3 and sizes == [1, 1, 3], "three variants " + str(variants))

func _test_reward(runner: Node, harness: PartOne.Harness) -> void:
	_enter(harness)
	harness.wait()
	harness.effects().clear()
	harness.talk().requested.clear()
	var clues: int = harness.screen().rules.clues().size()
	runner.assert_true(_to_reward(harness), "solved")
	runner.assert_true(harness.module.session.rounds(SCREEN_NAME) == 1 and harness.effects() == [RrfAssets.ANIMAL_RIDDLES_SOLVED_SOUND], "counted first, with the solved sound")
	var saved = RrfSession.load_from(SAVE_DIRECTORY, harness.module.session.clock_table)
	saved.sign_in(PLAYER_NAME)
	runner.assert_true(saved.rounds(SCREEN_NAME) == 1, "saved")
	var table = _table(harness)
	var requested = harness.talk().requested
	runner.assert_true(table.praise.has(requested[0]) and requested[1] == table.gestures.out and table.summary_openers.has(requested[2]) and requested[3] == table.gestures.back and requested[4] == str(int(table.clue_base) + harness.screen().rules.clues()[0]) and requested.size() > 4 + clues, "reward clips " + str(requested))
	var frame = harness.machine().line_frame(0)
	harness.step()
	runner.assert_true((harness.machine().line_frame(0) - frame + 23) % 23 == 3, "lines at 26")
	harness.button(0)
	harness.click_spot("babs")
	runner.assert_true(harness.state() == State.SOLVED, "nothing is cut")
	var board = harness.board()
	var launched = false
	runner.assert_true(harness.speak_until(func():
		launched = launched or harness.machine().animals().any(func(animal): return animal.line == RrfAnimalRiddlesAnimal.ENTRY_LINE)
		return harness.effects().has(RrfAssets.ANIMAL_RIDDLES_LOG_SOUND)), "the log change")
	runner.assert_true(not launched and board.text_block == null, "no launches, text gone")
	var positions: Array = []
	while not board.next_log_actor.drawn_cels.is_empty() and positions.size() < 40:
		positions.append(board.log_actor.base_position.x)
		harness.step()
	runner.assert_true(positions == range(1, LOG_MOVES + 1).map(func(move): return move * LOG_STEP), "logs move " + str(positions))
	runner.assert_true(board.log_actor.base_position == Vector2i.ZERO and harness.machine().animals().all(func(animal): return not animal.is_shown()), "one empty log in place")
	runner.assert_true(harness.speak_until(func(): return harness.state() == State.TELLING), "the next riddle")
	runner.assert_true(harness.module.session.rounds(SCREEN_NAME) == 1 and board.text_block != null, "counted once")

func _test_leave_reward(runner: Node, harness: PartOne.Harness) -> void:
	_count(harness, OTHER_ACTIVITY, 3)
	harness.module.session.clear_first_visit(SCREEN_NAME)
	harness.arrive(true)
	runner.assert_true(_to_reward(harness), "solved")
	harness.click_spot("exit")
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.current_screen == "workshop" and harness.module.flow.overlays().is_empty() and harness.module.session.rounds(SCREEN_NAME) == 1 and harness.module.session.due_hour() != 0, "the round is kept and no movie")

func _test_hour_movie(runner: Node, harness: PartOne.Harness) -> void:
	_count(harness, OTHER_ACTIVITY, 3)
	harness.module.session.clear_first_visit(SCREEN_NAME)
	harness.arrive(true)
	runner.assert_true(_to_reward(harness), "solved")
	runner.assert_true(harness.speak_until(func(): return harness.module.flow.top_screen() is RrfHourMovie), "the movie")
	_end_movie(harness)
	harness.step()
	runner.assert_true(harness.state() == State.TELLING and _loop_plays(harness) and harness.module.session.due_hour() == 0, "then the riddle and the loop")

func _test_completion(runner: Node, harness: PartOne.Harness) -> void:
	_count(harness, SCREEN_NAME, ROUND_CAP - 2)
	_enter(harness)
	for is_complete in [false, true, true]:
		harness.talk().requested.clear()
		runner.assert_true(_to_reward(harness), "solved")
		runner.assert_true(harness.speak_until(func(): return harness.state() == State.TELLING), "next")
		var requested = harness.talk().requested
		runner.assert_true(requested.has("5010") == is_complete and requested.has("5011") == is_complete, "completion sounds " + str(requested))

func _test_finale(runner: Node, harness: PartOne.Harness) -> void:
	for rule in harness.module.session.clock_table.activities:
		_count(harness, rule.activity, int(rule.rounds) - (1 if rule.activity == SCREEN_NAME else 0))
	harness.module.session.mark_hour_shown(11)
	harness.module.session.clear_first_visit(SCREEN_NAME)
	harness.arrive(true)
	runner.assert_true(_to_reward(harness), "solved")
	var talk = harness.talk()
	runner.assert_true(harness.speak_until(func(): return harness.module.flow.top_screen() is RrfHourMovie), "the last movie")
	_end_movie(harness)
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.current_screen == "finale" and not talk.requested.has("5010"), "to the finale without sounds")

func _test_overlays(runner: Node, harness: PartOne.Harness) -> void:
	_enter(harness)
	_ctrl_p(harness)
	runner.assert_true(harness.module.flow.overlays().is_empty(), "no board while telling")
	harness.wait()
	harness.clear_lines()
	harness.throw_to_log(0, true, 0)
	for way in ["board", "question", "speaking"]:
		var riddle: String = harness.screen().rules.text()
		var queued = harness.talk().queue._items.size()
		var line = harness.machine().animals()[0].line
		match way:
			"board":
				_ctrl_p(harness)
			"question":
				_ask(harness)
			"speaking":
				harness.click_spot("babs")
				_ctrl_p(harness)
				queued = 0
		runner.assert_true(not harness.module.flow.overlays().is_empty() and not _loop_plays(harness), way + " opens and stops the loop")
		_resume(harness)
		runner.assert_true(harness.screen().rules.text() == riddle and harness.machine().animals()[0].line == line and harness.talk().queue._items.size() >= queued - 1 and _loop_plays(harness), way + " keeps everything")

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
		"telling": func(): return harness.speak_until(func(): return harness.state() == State.TELLING),
		"claw": func():
			harness.wait()
			harness.clear_lines()
			harness.throw_to_log(0, false, 0)
			return harness.machine().animals()[0].claw_step >= 0,
		"reward": func(): return _to_reward(harness),
		"log change": func(): return _to_reward(harness) and harness.speak_until(func(): return not harness.board().next_log_actor.drawn_cels.is_empty()),
	}
	for stage_name in stages:
		_enter(harness, stage_name != "greeting")
		runner.assert_true(stages[stage_name].call(), stage_name + " is reached")
		_ask(harness)
		_resume(harness)
		runner.assert_true(harness.wait(), "no goes on from " + stage_name)

func _tap(harness: PartOne.Harness, spot_name: String) -> void:
	for pressed in [true, false]:
		var event = EngineTestSupport.mouse_press(harness.point_of(spot_name))
		event.pressed = pressed
		event.device = InputEvent.DEVICE_ID_EMULATION
		harness.module.flow.handle_input(event)

func _test_touch(runner: Node, harness: PartOne.Harness) -> void:
	_enter(harness)
	runner.assert_true(_to_reward(harness) and harness.speak_until(func(): return harness.state() == State.TELLING), "a round")
	harness.wait()
	harness.clear_lines()
	harness.effects().clear()
	_tap(harness, "button_2")
	runner.assert_true(harness.effects().has(RrfAssets.ANIMAL_RIDDLES_BUTTON_SOUND), "a tap on a button")
	_tap(harness, "babs")
	runner.assert_true(harness.state() == State.SPEAKING, "a tap on Babs")
	_tap(harness, "progress")
	harness.step(CHANGE_TICKS)
	var picture = harness.module.flow.top_screen() as RrfProgressPicture
	runner.assert_true(picture != null and picture.marks.drawn.filter(func(mark): return mark.activity == SCREEN_NAME).size() == 1, "the new mark")
	if picture == null:
		return
	harness.module.close_overlay(func(): harness.module.flow.top_screen().picture_closed())
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.state() == State.WAITING and harness.board().text_block != null and _loop_plays(harness), "back to waiting")

func _test_reward_click(runner: Node, harness: PartOne.Harness) -> void:
	_enter(harness)
	harness.wait()
	_fill_log(harness)
	harness.effects().clear()
	harness.click_spot("babs")
	_ctrl_p(harness)
	runner.assert_true(harness.state() == State.SOLVED and harness.module.flow.overlays().is_empty() and harness.module.session.rounds(SCREEN_NAME) == 1 and harness.effects().count(RrfAssets.ANIMAL_RIDDLES_SOLVED_SOUND) == 1, "dropped, counted once")
