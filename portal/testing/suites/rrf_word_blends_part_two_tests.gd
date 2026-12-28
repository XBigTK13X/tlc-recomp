extends RefCounted

const PartOne = preload("res://testing/suites/rrf_word_blends_tests.gd")
const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")

const SAVE_DIRECTORY = "user://test_rrf_word_blends_part_two/"
const SCREEN_NAME = "word_blends"
const OTHER_ACTIVITY = "missing_words"
const SEED = 29
const PLAYER_NAME = "Amy"
const TICK_LIMIT = 800
const CHANGE_TICKS = 2
const IDLE_TICKS = 500
const LAST_QUESTION = 3
const EMPTY_POINT = Vector2i(120, 10)
const COMING_UP = RrfWordBlendsScreen.State.COMING_UP
const ASKING = RrfWordBlendsScreen.State.ASKING
const WAITING = RrfWordBlendsScreen.State.WAITING
const EXPLAINING = RrfWordBlendsScreen.State.EXPLAINING
const GOING_DOWN = RrfWordBlendsScreen.State.GOING_DOWN
const GREETING = RrfWordBlendsScreen.State.GREETING
const REWARD = RrfWordBlendsScreen.State.REWARD
const NOTHING = RrfWordBlendsRules.NOTHING

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PartOne.PACK_PATH):
		print("SKIP: no retail pack at " + PartOne.PACK_PATH)
		return
	for test_name in [
		"_test_first_visit", "_test_greetings", "_test_rewards", "_test_cut_reward", "_test_hour_movie", "_test_completion", "_test_level_announcement",
		"_test_idle",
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
	harness.module.session.clear_first_visit("treehouse")
	return harness

func _enter(harness: PartOne.Harness, is_cut: bool = true) -> void:
	harness.module.session.clear_first_visit(SCREEN_NAME)
	harness.arrive(is_cut)

func _count(harness: PartOne.Harness, activity: String, rounds: int) -> void:
	for ii in rounds:
		harness.module.session.count_round(activity)

func _ids(harness: PartOne.Harness, speech: Array) -> Array:
	return harness.rules().resolve(speech).map(func(line): return str(line[1]))

func _ctrl_p(harness: PartOne.Harness) -> void:
	var chord = EngineTestSupport.key_press(KEY_P)
	chord.ctrl_pressed = true
	harness.module.flow.handle_input(chord)
	harness.step(CHANGE_TICKS)

func _to_reward(harness: PartOne.Harness) -> bool:
	if not harness.wait():
		return false
	harness.rules()._question = LAST_QUESTION
	harness.click_place(harness.rules().answer_place())
	return harness.reach(REWARD)

func _speak_reward(harness: PartOne.Harness) -> void:
	harness.speak_until(func(): return harness.screen().state != REWARD or harness.module.flow.top_screen() is RrfHourMovie)

func _finish_round(runner: Node, harness: PartOne.Harness) -> void:
	runner.assert_true(_to_reward(harness), "the reward is reached")
	_speak_reward(harness)

func _end_movie(harness: PartOne.Harness) -> void:
	harness.module.flow.top_screen().handle_back()
	for ii in TICK_LIMIT:
		if harness.module.flow.overlays().is_empty():
			return
		harness.step()

func _click_everything(harness: PartOne.Harness) -> void:
	for spot_name in ["progress", "owl", "helper", "place_0", "place_1", "place_2"]:
		harness.click_spot(spot_name)
	harness.click(Vector2(EMPTY_POINT))
	harness.press(KEY_SPACE)

func _test_first_visit(runner: Node, harness: PartOne.Harness) -> void:
	harness.arrive(false)
	var screen = harness.screen()
	var expected = _ids(harness, harness.table().first_visit[0])
	runner.assert_true(screen.state == GREETING and screen.is_first_greeting and screen.talk.requested == expected and expected.size() == 13, "thirteen clips in order")
	_click_everything(harness)
	_ctrl_p(harness)
	runner.assert_true(screen.state == GREETING and screen.talk.requested == expected and harness.module.flow.overlays().is_empty(), "the first greeting is locked")
	harness.module.ask_to_leave()
	harness.step(CHANGE_TICKS)
	var queued = screen.talk.queue._items.size()
	harness.module.close_overlay_and_resume()
	harness.step(CHANGE_TICKS)
	runner.assert_true(screen.state == GREETING and screen.talk.queue._items.size() == queued - 1, "no goes on with the next clip")
	for leave in [func(): harness.click_spot("exit"), func(): harness.press(KEY_ESCAPE)]:
		harness.arrive(false)
		leave.call()
		harness.step(CHANGE_TICKS)
		runner.assert_true(harness.module.current_screen == "treehouse" and harness.module.session.is_first_visit(SCREEN_NAME), "leaving early keeps the flag")
	harness.arrive(false)
	runner.assert_true(harness.reach(COMING_UP) and not harness.module.session.is_first_visit(SCREEN_NAME), "the bar comes up and the flag is cleared")
	var saved = RrfSession.load_from(SAVE_DIRECTORY, harness.module.session.clock_table)
	saved.sign_in(PLAYER_NAME)
	runner.assert_true(not saved.is_first_visit(SCREEN_NAME), "the flag is saved")

func _test_greetings(runner: Node, harness: PartOne.Harness) -> void:
	var heard: Array = []
	for ii in 6:
		_enter(harness, false)
		heard.append(harness.screen().talk.requested.duplicate())
	var variants = harness.table().greetings.map(func(speech): return _ids(harness, speech))
	runner.assert_true(heard.slice(0, 3) == heard.slice(3, 6) and variants.all(func(variant): return heard.slice(0, 3).has(variant)), "three greetings in a cycle")
	var cuts = [func(): harness.click_place(0), func(): harness.click_spot("owl"), func(): harness.press(KEY_SPACE), func(): _ctrl_p(harness)]
	for cut in cuts:
		_enter(harness, false)
		cut.call()
		var screen = harness.screen()
		runner.assert_true(screen.state == COMING_UP and screen.talk.requested.is_empty() and harness.rules().chosen() == NOTHING and harness.module.flow.overlays().is_empty(), "a cut brings the bar and does nothing else")

func _test_rewards(runner: Node, harness: PartOne.Harness) -> void:
	harness.module.session.mark_hour_shown(12)
	_enter(harness)
	var sheets: Array = []
	for round_number in 5:
		runner.assert_true(harness.wait(), "waiting")
		harness.rules()._question = LAST_QUESTION
		harness.click_place(harness.rules().answer_place())
		runner.assert_true(harness.reach(COMING_UP), "the bar comes up again")
		var screen = harness.screen()
		var board = harness.board()
		runner.assert_true(board.reward != null and board.reward.base_position.y == board.offset and board.offset > 0 and not board.places[0].is_active(), "the bar carries the animation")
		runner.assert_true(harness.module.session.rounds(SCREEN_NAME) == mini(round_number + 1, 4), "the round is counted first")
		runner.assert_true(harness.reach(REWARD), "rewarding")
		var entry: Dictionary = screen.reward.entry
		sheets.append(str(entry.sheet))
		var animations = range(screen.talk.queue._items.size()).filter(func(index): return screen.talk.queue._items[index] is RrfQueueAnimation)
		runner.assert_true(screen.talk.requested == _ids(harness, entry.before) + _ids(harness, entry.after) and animations == [entry.before.size()], "the animation runs between the lines")
		_speak_reward(harness)
		runner.assert_true(screen.state == GOING_DOWN, "then the bar goes down")
	var expected = harness.table().rewards.map(func(entry): return str(entry.sheet))
	runner.assert_true(sheets.slice(0, 4) == expected and expected.has(sheets[4]), "rewards follow the count " + str(sheets))
	runner.assert_true(harness.table().rewards[2].after[0][0] == "helper", "the third has the helper's extra line")

func _test_cut_reward(runner: Node, harness: PartOne.Harness) -> void:
	_count(harness, OTHER_ACTIVITY, 3)
	_enter(harness)
	_to_reward(harness)
	var word = harness.rules().word()
	harness.click_place(0)
	harness.step()
	runner.assert_true(harness.module.flow.top_screen() is RrfHourMovie, "a cut reward still brings the movie")
	_end_movie(harness)
	runner.assert_true(harness.screen().state == GOING_DOWN, "then the bar goes down")
	runner.assert_true(harness.wait() and not is_same(harness.rules().word(), word) and harness.board().reward == null and harness.board().places[0].is_active(), "a new word comes up")
	_to_reward(harness)
	harness.press(KEY_SPACE)
	runner.assert_true(harness.screen().state == GOING_DOWN, "without a movie it goes down at once")

func _test_hour_movie(runner: Node, harness: PartOne.Harness) -> void:
	_count(harness, OTHER_ACTIVITY, 2)
	_enter(harness)
	_finish_round(runner, harness)
	runner.assert_true(harness.screen().state == GOING_DOWN and harness.module.flow.overlays().is_empty(), "no movie at three")
	_to_reward(harness)
	harness.click_spot("exit")
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.current_screen == "treehouse" and harness.module.session.rounds(SCREEN_NAME) == 2 and harness.module.session.due_hour() != 0, "leaving keeps the round")
	_enter(harness)
	_to_reward(harness)
	_speak_reward(harness)
	harness.step()
	runner.assert_true(harness.module.flow.top_screen() is RrfHourMovie, "the movie comes after the next round")

func _test_completion(runner: Node, harness: PartOne.Harness) -> void:
	_count(harness, SCREEN_NAME, 2)
	harness.module.session.mark_hour_shown(12)
	_enter(harness)
	for is_complete in [false, true, true]:
		_finish_round(runner, harness)
		var screen = harness.screen()
		var requested: Array = screen.talk.requested
		runner.assert_true(requested.has("5010") == is_complete and requested.has("5011") == is_complete, "completion sounds " + str(requested))
		var offset = harness.board().offset
		harness.step()
		runner.assert_true(harness.board().offset > offset, "the bar moves meanwhile")
		if is_complete:
			harness.reach(ASKING)
			requested = screen.talk.requested
			runner.assert_true(requested.find("5011") < requested.find(str(harness.rules().word().clip)), "the asking waits for them")

func _explains(harness: PartOne.Harness, level: int) -> bool:
	var speeches = harness.table().explanations[level - 1].map(func(speech): return _ids(harness, speech))
	return speeches.has(harness.screen().talk.requested.slice(0, 3))

func _test_level_announcement(runner: Node, harness: PartOne.Harness) -> void:
	harness.module.session.mark_hour_shown(12)
	_enter(harness)
	harness.reach(ASKING)
	runner.assert_true(harness.screen().talk.requested.size() == 2, "no announcement on entry")
	for entry in [[2, true], [2, false], [3, true]]:
		_finish_round(runner, harness)
		harness.reach(ASKING)
		runner.assert_true(harness.module.session.level(SCREEN_NAME) == entry[0] and _explains(harness, entry[0]) == entry[1], "announcement " + str(entry) + " " + str(harness.screen().talk.requested))

func _test_idle(runner: Node, harness: PartOne.Harness) -> void:
	_enter(harness)
	harness.wait()
	harness.press(KEY_SPACE)
	harness.step(IDLE_TICKS - 1)
	harness.press(KEY_SPACE)
	harness.step(IDLE_TICKS - 1)
	runner.assert_true(harness.screen().state == WAITING, "a key restarts the wait")
	var lines: Array = []
	for ii in 6:
		harness.step(1 if ii == 0 else IDLE_TICKS)
		var requested: Array = harness.screen().talk.requested
		runner.assert_true(harness.screen().state == EXPLAINING and requested.size() == 5 and requested.has(str(harness.rules().word().clip)), "idle " + str(ii))
		lines.append(requested[0])
		harness.press(KEY_SPACE)
		runner.assert_true(harness.screen().state == WAITING, "it can be cut")
	runner.assert_true(lines.slice(0, 3) == lines.slice(3, 6) and lines[0] != lines[1] and lines[1] != lines[2], "three in a cycle " + str(lines))
	harness.click_spot("owl")
	var hint = harness.screen().talk.requested.duplicate()
	harness.screen().on_idle()
	runner.assert_true(harness.screen().talk.requested == hint, "none while talking")
	harness.press(KEY_SPACE)
	harness.screen().restart_idle()
	harness.screen().on_idle()
	harness.step(IDLE_TICKS / 2)
	harness.wait()
	harness.step(IDLE_TICKS / 2)
	runner.assert_true(harness.screen().state != WAITING, "speech counts as idle time")
