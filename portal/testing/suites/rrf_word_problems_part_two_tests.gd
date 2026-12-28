extends RefCounted

const PartOne = preload("res://testing/suites/rrf_word_problems_tests.gd")
const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const State = RrfWordProblemsScreen.State

const SCREEN_NAME = "word_problems"
const OTHER_ACTIVITY = "missing_words"
const CHANGE_TICKS = 3
const IDLE_TICKS = 500
const SLIDE_DISTANCE = 280
const COMPLETION_SOUNDS = ["5010", "5011"]

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PartOne.PACK_PATH):
		print("SKIP: no retail pack at " + PartOne.PACK_PATH)
		return
	for test_name in [
		"_test_first_visit", "_test_later_greeting", "_test_reward", "_test_counting",
		"_test_hour_and_completion", "_test_idle", "_test_overlays",
	]:
		var harness = _open(runner)
		call(test_name, runner, harness)
		harness.stop()

func _open(runner: Node) -> PartOne.Harness:
	return PartOne.new()._open(runner)

func _enter(harness: PartOne.Harness) -> void:
	harness.module.replace_screen(SCREEN_NAME)
	harness.step(CHANGE_TICKS)

func _count(harness: PartOne.Harness, activity: String, rounds: int) -> void:
	for ii in rounds:
		harness.module.session.count_round(activity)

func _right(harness: PartOne.Harness) -> void:
	harness.type(harness.problem().answer)
	harness.key(KEY_ENTER)

func _to_reward(harness: PartOne.Harness) -> void:
	harness.wait()
	for ii in 3:
		_right(harness)
		harness.wait()
	_right(harness)

func _ids(speech: Array) -> Array:
	return speech.map(func(clip): return str(int(clip)))

func _ctrl_p(harness: PartOne.Harness) -> void:
	var chord = EngineTestSupport.key_press(KEY_P)
	chord.ctrl_pressed = true
	harness.module.flow.handle_input(chord)
	harness.step(CHANGE_TICKS)

func _is_first(harness: PartOne.Harness) -> bool:
	return harness.module.session.is_first_visit(SCREEN_NAME)

func _test_first_visit(runner: Node, harness: PartOne.Harness) -> void:
	harness.module.session.create_profile("Ben")
	harness.module.session.sign_in("Ben")
	_enter(harness)
	var table: Dictionary = harness.screen()._table
	runner.assert_true(harness.state() == State.GREETING and harness.talk().requested == _ids(table.first_visit), "three Papa clips " + str(harness.talk().requested))
	harness.click_spot("up")
	harness.click_spot("papa")
	harness.type(3)
	harness.key(KEY_SPACE)
	harness.key(KEY_ENTER)
	_ctrl_p(harness)
	runner.assert_true(harness.state() == State.GREETING and harness.module.flow.overlays().is_empty(), "nothing cuts it")
	harness.key(KEY_ESCAPE)
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.current_screen == "store" and _is_first(harness), "leaving early keeps the flag")
	_enter(harness)
	runner.assert_true(harness.speak_until(func(): return harness.state() == State.TELLING), "then the story")
	runner.assert_true(not _is_first(harness) and harness.talk().papa.pose == 0, "flag cleared")

func _test_later_greeting(runner: Node, harness: PartOne.Harness) -> void:
	var cuts = [func(): harness.click_spot("up"), func(): harness.type(4), func(): harness.key(KEY_SPACE), func(): _ctrl_p(harness)]
	for cut in cuts:
		_enter(harness)
		var table: Dictionary = harness.screen()._table
		var requested = harness.talk().requested
		runner.assert_true(requested.size() == 2 and _ids(table.greetings).has(requested[0]) and requested[1] == str(int(table.greeting_end)), "Papa then the cub " + str(requested))
		cut.call()
		runner.assert_true(harness.state() == State.TELLING and harness.rules().entry() == 0 and harness.module.flow.overlays().is_empty(), "a cut starts the story and does nothing else")
	_enter(harness)
	harness.key(KEY_ENTER)
	harness.key(KEY_UP)
	runner.assert_true(harness.state() == State.GREETING, "Enter and arrows do not cut")

func _test_reward(runner: Node, harness: PartOne.Harness) -> void:
	_enter(harness)
	harness.key(KEY_SPACE)
	_to_reward(harness)
	var table: Dictionary = harness.screen()._table
	var board = harness.board()
	var clipboard = harness.clipboard()
	var rabbit = harness.talk().rabbit
	runner.assert_true(harness.state() == State.REWARD and harness.problem().picture == 0, "the fourth right answer rewards")
	var seen: Array = []
	var lowest = [0]
	var rabbit_frames: Array = []
	var shifts: Array = []
	harness.speak_until(func():
		var mark = ""
		if board.picture_shown and board.shift > 0 and clipboard.offset > 0:
			mark = "push"
			shifts.append(board.shift)
			rabbit_frames.append(rabbit.shown_frames.count(-1) == rabbit.shown_frames.size())
		elif clipboard.offset > 0:
			mark = "clipboard"
		elif board.picture_shown:
			mark = "picture"
		if mark != "" and not seen.has(mark):
			seen.append(mark)
		lowest[0] = maxi(lowest[0], clipboard.offset)
		if clipboard.offset > 0:
			runner.assert_true(clipboard.digit_frames.count(-1) == 8, "digits hidden")
		return harness.state() != State.REWARD)
	runner.assert_true(seen == ["picture", "clipboard", "push"], "order " + str(seen))
	runner.assert_true(lowest[0] == SLIDE_DISTANCE and clipboard.offset == 0, "the clipboard goes down and comes back")
	runner.assert_true(rabbit_frames.slice(0, 3).all(func(is_hidden): return not is_hidden) and rabbit_frames.slice(3).all(func(is_hidden): return is_hidden), "the rabbit hides after three steps " + str(rabbit_frames))
	runner.assert_true(not board.picture_shown and board.parked_frames == [0, 1, 2], "parked again")
	var queued = ["14636", "2524", "2522", str(int(table.rewards[0].cub)), "2524", "2526", str(int(table.rewards[0].rabbit))]
	var requested = harness.talk().requested
	var start = requested.find("14636")
	runner.assert_true(requested.slice(start, start + queued.size()) == queued, "queued sounds and clips " + str(requested))
	var played = ["14638", "14634", "14635"].map(func(sound): return requested.find(sound))
	runner.assert_true(played[0] > start and played[0] < played[1] and played[1] < played[2], "picture, clipboard down, clipboard up " + str(played))

func _test_counting(runner: Node, harness: PartOne.Harness) -> void:
	_enter(harness)
	harness.key(KEY_SPACE)
	_to_reward(harness)
	harness.speak_until(func(): return harness.clipboard().offset > 0)
	runner.assert_true(harness.module.session.rounds(SCREEN_NAME) == 0, "not counted during the reward")
	harness.click_spot("exit")
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.current_screen == "store" and harness.module.session.rounds(SCREEN_NAME) == 0, "leaving loses the round")
	_enter(harness)
	harness.key(KEY_SPACE)
	_to_reward(harness)
	harness.speak_until(func(): return harness.module.session.rounds(SCREEN_NAME) == 1)
	runner.assert_true(harness.clipboard().offset == 0, "counted after the clipboard is up")

func _heard(harness: PartOne.Harness) -> Array:
	var heard: Array = []
	harness.speak_until(func():
		heard.append_array(harness.talk().requested)
		return harness.state() == State.WAITING or not harness.module.flow.overlays().is_empty())
	return heard

func _test_hour_and_completion(runner: Node, harness: PartOne.Harness) -> void:
	_count(harness, SCREEN_NAME, 6)
	_enter(harness)
	harness.key(KEY_SPACE)
	for is_complete in [false, true, true]:
		_to_reward(harness)
		var heard = _heard(harness)
		runner.assert_true(COMPLETION_SOUNDS.all(func(sound): return heard.has(sound) == is_complete), "completion sounds " + str(is_complete))
	harness.module.session.create_profile("Ben")
	harness.module.session.sign_in("Ben")
	harness.module.session.clear_first_visit(SCREEN_NAME)
	_count(harness, OTHER_ACTIVITY, 3)
	_enter(harness)
	harness.key(KEY_SPACE)
	_to_reward(harness)
	_heard(harness)
	runner.assert_true(harness.module.flow.top_screen() is RrfHourMovie, "the hour movie when due")

func _test_idle(runner: Node, harness: PartOne.Harness) -> void:
	_enter(harness)
	harness.key(KEY_SPACE)
	harness.wait()
	harness.key(KEY_SPACE)
	harness.step(IDLE_TICKS - 1)
	runner.assert_true(harness.state() == State.WAITING, "none before")
	harness.step()
	var help = str(int(harness.screen()._table.help))
	runner.assert_true(harness.state() == State.SPEAKING and harness.talk().requested.has(help), "help at tick 500")
	harness.key(KEY_SPACE)
	runner.assert_true(harness.state() == State.WAITING, "it can be cut")
	harness.screen().restart_idle()
	harness.screen().on_idle()
	harness.step(IDLE_TICKS / 2)
	harness.wait()
	harness.step(IDLE_TICKS / 2)
	runner.assert_true(harness.screen().state != State.WAITING, "speech counts as idle time")

func _test_overlays(runner: Node, harness: PartOne.Harness) -> void:
	_enter(harness)
	harness.key(KEY_SPACE)
	_ctrl_p(harness)
	runner.assert_true(harness.module.flow.overlays().is_empty(), "no board while telling")
	harness.wait()
	harness.type(7)
	var problem = harness.problem()
	for way in ["board", "question", "speaking"]:
		match way:
			"board":
				_ctrl_p(harness)
			"question":
				harness.module.ask_to_leave()
				harness.step(CHANGE_TICKS)
			"speaking":
				harness.click_spot("cub")
				_ctrl_p(harness)
		runner.assert_true(not harness.module.flow.overlays().is_empty(), way + " opens")
		harness.module.close_overlay_and_resume()
		harness.step(CHANGE_TICKS)
		runner.assert_true(harness.state() == State.WAITING and harness.problem() == problem and harness.rules().entry() == 7, way + " keeps the problem")
