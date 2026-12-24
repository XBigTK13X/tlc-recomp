extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const PartOne = preload("res://testing/suites/rrf_missing_notes_tests.gd")
const State = RrfMissingNotesScreen.State

const SAVE_DIRECTORY = "user://test_rrf_missing_notes_part_two/"
const SCREEN_NAME = "missing_notes"
const OTHER_ACTIVITY = "missing_words"
const PLAYER_NAME = "Amy"
const SEED = 64
const ROUND_CAP = 8
const CHANGE_TICKS = 3
const PRESSED_TICKS = 3
const IDLE_TICKS = 500
const OTHER_ROUNDS = 3

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PartOne.PACK_PATH):
		print("SKIP: no retail pack at " + PartOne.PACK_PATH)
		return
	for test_name in [
		"_test_first_visit", "_test_later_greeting", "_test_help", "_test_behind_line", "_test_idle", "_test_reward",
		"_test_leave_reward", "_test_completion", "_test_finale", "_test_overlays", "_test_board_exit", "_test_question",
		"_test_touch",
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

func _count(harness: PartOne.Harness, activity: String, rounds: int) -> void:
	for ii in rounds:
		harness.module.session.count_round(activity)

func _ctrl_p(harness: PartOne.Harness) -> void:
	var chord = EngineTestSupport.key_press(KEY_P)
	chord.ctrl_pressed = true
	harness.module.flow.handle_input(chord)
	harness.step(CHANGE_TICKS)

func _resume(harness: PartOne.Harness) -> void:
	harness.module.close_overlay_and_resume()
	harness.step(CHANGE_TICKS)

func _ask(harness: PartOne.Harness) -> void:
	harness.module.ask_to_leave()
	harness.step(CHANGE_TICKS)

func _next_phrase(harness: PartOne.Harness) -> bool:
	harness.complete_phrase()
	return harness.speak_until(func(): return harness.state() == State.PLAYING)

func _to_reward(harness: PartOne.Harness) -> bool:
	for phrase in RrfMissingNotesRules.PHRASE_COUNT - 1:
		if not _next_phrase(harness):
			return false
	harness.complete_phrase()
	return harness.state() == State.SOLVED

func _movie_shows(harness: PartOne.Harness) -> bool:
	return harness.module.flow.top_screen() is RrfHourMovie

func _end_movie(harness: PartOne.Harness) -> void:
	harness.module.flow.top_screen().handle_back()
	for ii in PartOne.TICK_LIMIT:
		if harness.module.flow.overlays().is_empty():
			return
		harness.step()

func _test_first_visit(runner: Node, harness: PartOne.Harness) -> void:
	harness.module.session.mark_hour_shown(12)
	harness.arrive(false)
	var lines: Array = harness.table().first_visit
	var board = harness.board()
	runner.assert_true(harness.state() == State.GREETING and harness.talk().requested == Array([str(lines[0])], TYPE_STRING, "", null) + Array([str(lines[1])], TYPE_STRING, "", null), "Pierre then Mat")
	runner.assert_true(not board.note_actors[0].drawn_cels.is_empty() and board.arrow_place == RrfMissingNotesBoard.NO_PLACE, "the row and no arrow")
	for spot in ["keys", "pierre", "mat", "progress"]:
		harness.click_spot(spot)
	harness.key(KEY_A)
	harness.key(KEY_SPACE)
	_ctrl_p(harness)
	runner.assert_true(harness.state() == State.GREETING and harness.module.flow.overlays().is_empty() and harness.effects().is_empty() and harness.talk().queue.is_busy(), "nothing cuts it")
	harness.click_spot("exit")
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.current_screen == "studio" and harness.module.session.is_first_visit(SCREEN_NAME), "leaving early keeps the flag")
	harness.arrive(false)
	runner.assert_true(harness.speak_until(func(): return harness.state() == State.PLAYING) and not harness.module.session.is_first_visit(SCREEN_NAME), "then playing and the flag is cleared")

func _test_later_greeting(runner: Node, harness: PartOne.Harness) -> void:
	_enter(harness, false)
	runner.assert_true(harness.state() == State.GREETING and harness.table().greetings.has(harness.talk().requested.back()), "one of four")
	harness.click_spot("mat")
	runner.assert_true(harness.state() == State.PLAYING and harness.talk().requested.size() == 2 and harness.table().tune_openings.has(harness.talk().requested.back()), "a click only cuts")

func _test_help(runner: Node, harness: PartOne.Harness) -> void:
	for rounds in [0, 2, 4]:
		_count(harness, SCREEN_NAME, rounds)
		_enter(harness)
		harness.wait()
		var level = harness.module.session.level(SCREEN_NAME)
		harness.click_spot("mat")
		runner.assert_true(harness.state() == State.SPEAKING and harness.talk().requested.back() == str(harness.table().help[level - 1]), "help at level " + str(level))
	var frames: Array = []
	for ii in 12:
		harness.step()
		frames.append(harness.board().arrow_frame)
	runner.assert_true(frames.all(func(frame): return frame == 0), "the arrow rests")
	harness.press_key(harness.right_key())
	runner.assert_true(harness.state() == State.PRESSED and harness.effects().size() > 0, "a key cuts and plays")
	harness.step(PRESSED_TICKS)
	harness.click_spot("mat")
	var effect_count = harness.effects().size()
	harness.key(KEY_A)
	runner.assert_true(harness.state() == State.WAITING and not harness.talk().is_speaking() and harness.effects().size() == effect_count, "a key press cuts only")

func _test_behind_line(runner: Node, harness: PartOne.Harness) -> void:
	_enter(harness)
	harness.wait()
	harness.press_key(harness.wrong_key())
	harness.step(PRESSED_TICKS)
	harness.click_spot("mat")
	runner.assert_true(harness.state() == State.SPEAKING and harness.talk().queue._items.size() == 2, "help behind the line")
	harness.click(Vector2(600, 20))
	runner.assert_true(harness.state() == State.WAITING and not harness.talk().is_speaking(), "both are cut")
	harness.press_key(harness.wrong_key())
	harness.step(PRESSED_TICKS)
	harness.click_spot("pierre")
	harness.click(Vector2(600, 20))
	harness.key(KEY_A)
	runner.assert_true(harness.state() == State.PLAYING and harness.talk().queue._items.size() >= 3, "Pierre behind the line cannot be cut")

func _test_idle(runner: Node, harness: PartOne.Harness) -> void:
	_enter(harness)
	harness.wait()
	harness.screen().restart_idle()
	harness.step(IDLE_TICKS - 1)
	runner.assert_true(harness.state() == State.WAITING, "not before fifty seconds")
	harness.step()
	runner.assert_true(harness.state() == State.SPEAKING and harness.table().idle.has(harness.talk().requested.back()), "then idle")
	harness.click(Vector2(600, 20))
	runner.assert_true(harness.state() == State.WAITING and not harness.talk().is_speaking(), "it can be cut")
	harness.click_spot("pierre")
	var requested = harness.talk().requested.size()
	harness.screen().on_idle()
	runner.assert_true(harness.state() == State.PLAYING and harness.talk().requested.size() == requested, "none while playing")

func _test_reward(runner: Node, harness: PartOne.Harness) -> void:
	_count(harness, SCREEN_NAME, 2)
	_enter(harness)
	runner.assert_true(_to_reward(harness), "solved")
	var table = harness.table()
	var played: Dictionary = table.tunes[harness.rules().tune()]
	var expected = [played.title, table.round_remarks[2], played.song, table.closing_gesture, table.round_answers[2], table.round_gestures[2]].map(func(clip): return str(clip))
	var requested = harness.talk().requested
	runner.assert_true(harness.module.session.rounds(SCREEN_NAME) == 3 and table.praise.has(requested[requested.size() - 7]) and Array(requested.slice(requested.size() - 6)) == expected, "counted, then praise and the six clips")
	harness.click_spot("mat")
	_ctrl_p(harness)
	runner.assert_true(harness.state() == State.SOLVED and harness.module.flow.overlays().is_empty(), "no input")
	runner.assert_true(harness.speak_until(func(): return harness.state() == State.PLAYING) and harness.rules().phrase() == 0, "a new tune")

func _test_leave_reward(runner: Node, harness: PartOne.Harness) -> void:
	_count(harness, OTHER_ACTIVITY, OTHER_ROUNDS)
	harness.module.session.clear_first_visit(SCREEN_NAME)
	harness.arrive(true)
	runner.assert_true(_to_reward(harness) and not _movie_shows(harness), "no movie after three phrases")
	harness.click_spot("exit")
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.current_screen == "studio" and harness.module.session.rounds(SCREEN_NAME) == 1 and harness.module.session.due_hour() != 0, "the round is kept without a movie")
	harness.arrive(true)
	runner.assert_true(harness.state() == State.PLAYING and not _movie_shows(harness), "no movie at entry")
	harness.complete_phrase()
	runner.assert_true(harness.speak_until(func(): return _movie_shows(harness)), "it follows the first phrase")
	_end_movie(harness)
	harness.step()
	runner.assert_true(harness.state() == State.PLAYING and harness.module.session.due_hour() == 0 and harness.wait(), "then playing")
	runner.assert_true(_next_phrase(harness) and not _movie_shows(harness), "none when none is due")

func _test_completion(runner: Node, harness: PartOne.Harness) -> void:
	_count(harness, SCREEN_NAME, ROUND_CAP - 2)
	_enter(harness)
	for is_complete in [false, true]:
		harness.talk().requested.clear()
		runner.assert_true(_to_reward(harness) and harness.speak_until(func(): return harness.state() == State.PLAYING), "a tune")
		var requested = harness.talk().requested
		runner.assert_true(requested.has("5010") == is_complete and requested.has("5011") == is_complete, "sounds after the eighth tune only " + str(requested))
	harness.talk().requested.clear()
	runner.assert_true(_next_phrase(harness), "a further phrase")
	var after = harness.talk().requested
	runner.assert_true(after.has("5010") and after.has("5011") and after.find("5011") < after.size() - 1, "sounds again, before the opening")

func _test_finale(runner: Node, harness: PartOne.Harness) -> void:
	for rule in harness.module.session.clock_table.activities:
		_count(harness, rule.activity, int(rule.rounds) - (1 if rule.activity == SCREEN_NAME else 0))
	harness.module.session.mark_hour_shown(11)
	harness.module.session.clear_first_visit(SCREEN_NAME)
	harness.arrive(true)
	runner.assert_true(_to_reward(harness), "solved")
	var talk = harness.talk()
	runner.assert_true(harness.speak_until(func(): return _movie_shows(harness)), "the last movie")
	_end_movie(harness)
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.current_screen == "finale" and not talk.requested.has("5010"), "to the finale without sounds")

func _test_overlays(runner: Node, harness: PartOne.Harness) -> void:
	_enter(harness)
	_ctrl_p(harness)
	runner.assert_true(harness.module.flow.overlays().is_empty(), "no board while playing")
	harness.wait()
	harness.press_right()
	for way in ["board", "question", "speaking"]:
		var shown = harness.rules().shown()
		match way:
			"board":
				_ctrl_p(harness)
			"question":
				_ask(harness)
			"speaking":
				harness.click_spot("mat")
				_ctrl_p(harness)
		runner.assert_true(not harness.module.flow.overlays().is_empty() and harness.playing_keys().all(func(sound_key): return not harness.talk().requested.has(sound_key)), way + " opens in silence")
		_resume(harness)
		runner.assert_true(harness.state() == State.WAITING and harness.rules().shown() == shown and harness.rules().current() == 1 and harness.board().arrow_place == 1, way + " keeps the row and place")
	harness.click_spot("pierre")
	var queued = harness.talk().queue._items.size()
	_ask(harness)
	_resume(harness)
	runner.assert_true(harness.talk().queue._items.size() >= queued - 1 and harness.state() == State.PLAYING, "the queue is kept")
	_enter(harness, false)
	_ctrl_p(harness)
	runner.assert_true(harness.state() == State.PLAYING and harness.module.flow.overlays().is_empty(), "through a cut greeting it is dropped")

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
		"first greeting": func(): return harness.state() == State.GREETING,
		"later greeting": func(): return harness.state() == State.GREETING,
		"opening": func(): return harness.state() == State.PLAYING,
		"playing": func(): return harness.speak_until(func(): return harness.board().lit_place != RrfMissingNotesBoard.NO_PLACE),
		"pressed": func():
			harness.wait()
			harness.press_key(harness.right_key())
			return harness.state() == State.PRESSED,
		"wrong line": func():
			harness.wait()
			harness.press_key(harness.wrong_key())
			harness.step(PRESSED_TICKS)
			return harness.talk().is_speaking(),
		"tune reward": func(): return _to_reward(harness),
	}
	harness.module.session.mark_hour_shown(12)
	for stage_name in stages:
		if stage_name != "first greeting":
			harness.module.session.clear_first_visit(SCREEN_NAME)
		harness.arrive(not stage_name.ends_with("greeting"))
		runner.assert_true(stages[stage_name].call(), stage_name + " is reached")
		_ask(harness)
		_resume(harness)
		runner.assert_true(harness.wait(), "no goes on from " + stage_name)
	runner.assert_true(harness.module.session.rounds(SCREEN_NAME) == 1, "the round is counted once")

func _tap(harness: PartOne.Harness, point: Vector2) -> void:
	for pressed in [true, false]:
		var event = EngineTestSupport.mouse_press(point)
		event.pressed = pressed
		event.device = InputEvent.DEVICE_ID_EMULATION
		harness.module.flow.handle_input(event)

func _test_touch(runner: Node, harness: PartOne.Harness) -> void:
	_enter(harness)
	runner.assert_true(_to_reward(harness) and harness.speak_until(func(): return harness.state() == State.PLAYING) and harness.wait(), "a round")
	harness.effects().clear()
	_tap(harness, harness.key_point(harness.right_key()))
	runner.assert_true(harness.effects().size() == 1 and harness.state() == State.PRESSED, "a tap on a key")
	harness.step(PRESSED_TICKS)
	_tap(harness, harness.point_of("mat"))
	runner.assert_true(harness.state() == State.SPEAKING, "a tap on Mat")
	_tap(harness, harness.point_of("pierre"))
	runner.assert_true(harness.state() == State.PLAYING, "a tap on Pierre")
	harness.wait()
	var shown = harness.rules().shown()
	_tap(harness, harness.point_of("progress"))
	harness.step(CHANGE_TICKS)
	var picture = harness.module.flow.top_screen() as RrfProgressPicture
	runner.assert_true(picture != null and picture.marks.drawn.filter(func(mark): return mark.activity == SCREEN_NAME).size() == 1, "the new mark")
	if picture == null:
		return
	harness.module.close_overlay(func(): harness.module.flow.top_screen().picture_closed())
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.state() == State.WAITING and harness.rules().shown() == shown and not harness.board().note_actors[0].drawn_cels.is_empty(), "the row is back")
