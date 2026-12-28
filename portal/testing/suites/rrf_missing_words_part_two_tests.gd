extends RefCounted

const PartOne = preload("res://testing/suites/rrf_missing_words_tests.gd")
const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")

const SAVE_DIRECTORY = "user://test_rrf_missing_words_part_two/"
const SCREEN_NAME = "missing_words"
const OTHER_ACTIVITY = "word_blends"
const SEED = 23
const PLAYER_NAME = "Amy"
const TICK_LIMIT = 1500
const CHANGE_TICKS = 2
const TURN_TICKS = 7
const IDLE_TICKS = 500
const EMPTY_POINT = Vector2i(120, 10)
const OWL_POINT = Vector2i(560, 300)
const STRIP_POINT = Vector2i(100, 450)
const PICTURE_POINT = Vector2i(40, 130)
const LIST_POINT = Vector2i(140, 340)
const WAITING = RrfMissingWordsScreen.State.WAITING
const TALKING = RrfMissingWordsScreen.State.TALKING
const GREETING = RrfMissingWordsScreen.State.GREETING
const REWARD = RrfMissingWordsScreen.State.REWARD
const NOTHING = RrfMissingWordsRules.NOTHING

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PartOne.PACK_PATH):
		print("SKIP: no retail pack at " + PartOne.PACK_PATH)
		return
	for test_name in ["_test_first_visit", "_test_greetings", "_test_story", "_test_hour_movie", "_test_completion", "_test_finale", "_test_idle", "_test_overlays", "_test_board_exit", "_test_question", "_test_touch"]:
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

func _enter(harness: PartOne.Harness, is_first: bool = false) -> void:
	if not is_first:
		harness.module.session.clear_first_visit(SCREEN_NAME)
	harness.module.replace_screen(SCREEN_NAME)
	harness.step(CHANGE_TICKS)

func _settle(harness: PartOne.Harness) -> void:
	_enter(harness)
	harness.press(KEY_SPACE)

func _count(harness: PartOne.Harness, activity: String, rounds: int) -> void:
	for ii in rounds:
		harness.module.session.count_round(activity)

func _finish_story(harness: PartOne.Harness) -> void:
	harness.screen().rules._page = 3
	harness.complete_page()
	harness.click_at(EMPTY_POINT)
	harness.step(TURN_TICKS)

func _speak_reward(harness: PartOne.Harness) -> void:
	for ii in TICK_LIMIT:
		if harness.screen().state != REWARD or harness.module.flow.top_screen() is RrfHourMovie:
			return
		harness.speak_step()

func _end_movie(harness: PartOne.Harness) -> void:
	harness.module.flow.top_screen().handle_back()
	for ii in TICK_LIMIT:
		if harness.module.flow.overlays().is_empty():
			return
		harness.step()

func _test_first_visit(runner: Node, harness: PartOne.Harness) -> void:
	_enter(harness, true)
	var screen = harness.screen()
	var table: Dictionary = screen._table
	var expected: Array = [table.turn_to_player] + table.first_visit + [table.turn_back]
	runner.assert_true(screen.state == GREETING and screen.is_first_greeting and screen.talk.requested == expected and expected.size() == 7, "seven clips " + str(screen.talk.requested))
	for point in [OWL_POINT, PICTURE_POINT, harness.word_point(0), EMPTY_POINT]:
		harness.click_at(point)
	harness.press(KEY_SPACE)
	harness.ctrl_p()
	runner.assert_true(screen.state == GREETING and harness.rules().carried() == NOTHING and harness.module.flow.overlays().is_empty(), "locked")
	harness.click_at(STRIP_POINT)
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.current_screen == "treehouse" and harness.module.session.is_first_visit(SCREEN_NAME), "leaving early keeps the flag")
	_enter(harness, true)
	harness.press(KEY_ESCAPE)
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.current_screen == "treehouse", "escape leaves too")
	_enter(harness, true)
	runner.assert_true(harness.speak_until(WAITING) and not harness.module.session.is_first_visit(SCREEN_NAME), "the flag is cleared at the end")
	var saved = RrfSession.load_from(SAVE_DIRECTORY, harness.module.session.clock_table)
	saved.sign_in(PLAYER_NAME)
	runner.assert_true(not saved.is_first_visit(SCREEN_NAME), "and saved")

func _test_greetings(runner: Node, harness: PartOne.Harness) -> void:
	var lines: Array = []
	var sounds: Array = []
	for ii in 6:
		_enter(harness)
		var requested: Array = harness.screen().talk.requested
		runner.assert_true(harness.screen().state == GREETING and requested.size() == 4, "four clips " + str(requested))
		lines.append(requested[1])
		sounds.append(requested[2])
	runner.assert_true(lines.slice(0, 3) == lines.slice(3, 6) and lines[0] != lines[1] and lines[1] != lines[2] and lines[0] != lines[2], "three in a cycle " + str(lines))
	runner.assert_true(range(5).all(func(ii): return sounds[ii] != sounds[ii + 1]), "two sounds alternate " + str(sounds))
	harness.pick_up(0)
	runner.assert_true(harness.screen().state == WAITING and harness.rules().carried() == 0, "a click cuts and acts")

func _test_story(runner: Node, harness: PartOne.Harness) -> void:
	_settle(harness)
	for entry in [[1, 0], [8, 6], [8, 0]]:
		_count(harness, SCREEN_NAME, entry[1])
		harness.module.session.mark_hour_shown(12)
		_finish_story(harness)
		var screen = harness.screen()
		var clips: Array = screen.rules.finished_clips(entry[0])
		runner.assert_true(screen.state == REWARD and screen.talk.requested.slice(screen.talk.requested.size() - clips.size()) == clips, "clip for " + str(entry[0]) + " " + str(screen.talk.requested))
		runner.assert_true(harness.rules().page() == 0 and harness.board().list_actors.size() == harness.rules().choices().size(), "the new page shows")
		harness.click_at(OWL_POINT)
		harness.press(KEY_SPACE)
		harness.ctrl_p()
		runner.assert_true(screen.state == REWARD and harness.module.flow.overlays().is_empty(), "no cut")
		runner.assert_true(harness.speak_until(WAITING), "then waiting")
		harness.click_at(PICTURE_POINT)
		harness.step(CHANGE_TICKS)
		var picture = harness.module.flow.top_screen() as RrfProgressPicture
		var drawn = picture.marks.drawn.filter(func(mark): return mark.activity == SCREEN_NAME).size()
		runner.assert_true(drawn == entry[0], "the new mark is on the picture " + str([drawn, entry]))
		picture.handle_back()
		harness.step(CHANGE_TICKS)

func _test_hour_movie(runner: Node, harness: PartOne.Harness) -> void:
	_count(harness, OTHER_ACTIVITY, 2)
	_settle(harness)
	_finish_story(harness)
	_speak_reward(harness)
	runner.assert_true(harness.screen().state == WAITING and harness.module.flow.overlays().is_empty(), "no movie at three")
	_finish_story(harness)
	_speak_reward(harness)
	harness.step()
	runner.assert_true(harness.module.flow.top_screen() is RrfHourMovie, "the movie at four")
	_end_movie(harness)
	runner.assert_true(harness.screen().state == WAITING and harness.rules().page() == 0, "waiting with the new page")
	harness.step(IDLE_TICKS - 1)
	runner.assert_true(harness.screen().state == WAITING, "the idle wait restarts")
	harness.step()
	runner.assert_true(harness.screen().state == TALKING, "idle after it")
	_count(harness, OTHER_ACTIVITY, 3)
	_count(harness, "coin_counter", 1)
	harness.press(KEY_SPACE)
	_finish_story(harness)
	harness.click_at(STRIP_POINT)
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.current_screen == "treehouse" and harness.module.session.rounds(SCREEN_NAME) == 3 and harness.module.session.due_hour() != 0, "leaving keeps the round " + str([harness.module.current_screen, harness.module.session.rounds(SCREEN_NAME), harness.module.session.total_rounds(), harness.module.session.due_hour()]))
	_enter(harness)
	harness.press(KEY_SPACE)
	_finish_story(harness)
	_speak_reward(harness)
	harness.step()
	runner.assert_true(harness.module.flow.top_screen() is RrfHourMovie, "the movie comes after the next round")

func _test_completion(runner: Node, harness: PartOne.Harness) -> void:
	_count(harness, SCREEN_NAME, 6)
	harness.module.session.mark_hour_shown(12)
	_settle(harness)
	for entry in [[7, false], [8, true], [8, true]]:
		_finish_story(harness)
		_speak_reward(harness)
		var requested: Array = harness.screen().talk.requested
		runner.assert_true(harness.screen().state == WAITING and requested.has("5010") == entry[1] and requested.has("5011") == entry[1], "sounds at " + str(entry) + " " + str(requested))
		if entry[1]:
			harness.click_at(harness.word_point(0))
			runner.assert_true(harness.rules().carried() == 0, "the player can act meanwhile")
			harness.click_at(LIST_POINT)
		harness.press(KEY_SPACE)
		harness.screen().talk.clear()

func _test_finale(runner: Node, harness: PartOne.Harness) -> void:
	for rule in harness.module.session.clock_table.activities:
		_count(harness, rule.activity, int(rule.rounds) - (1 if rule.activity == SCREEN_NAME else 0))
	harness.module.session.mark_hour_shown(11)
	_settle(harness)
	runner.assert_true(harness.module.session.total_rounds() == 47, "one round to go")
	_finish_story(harness)
	var talk = harness.screen().talk
	_speak_reward(harness)
	harness.step()
	runner.assert_true(harness.module.flow.top_screen() is RrfHourMovie, "the last hour movie")
	_end_movie(harness)
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.current_screen == "finale" and not talk.requested.has("5010"), "to the finale without sounds")

func _test_idle(runner: Node, harness: PartOne.Harness) -> void:
	_settle(harness)
	harness.step(IDLE_TICKS - 1)
	harness.press(KEY_SPACE)
	harness.step(IDLE_TICKS - 1)
	runner.assert_true(harness.screen().state == WAITING, "a key restarts the wait")
	var lines: Array = []
	for ii in 6:
		harness.step(1 if ii == 0 else IDLE_TICKS)
		runner.assert_true(harness.screen().state == TALKING and harness.screen().talk.requested.size() == 3, "idle " + str(ii))
		lines.append(harness.screen().talk.requested[1])
		harness.speak_until(WAITING)
		harness.press(KEY_SPACE)
		harness.step(0 if ii == 5 else 1)
		harness.press(KEY_SPACE)
	runner.assert_true(lines.slice(0, 3) == lines.slice(3, 6) and lines[0] != lines[1] and lines[1] != lines[2], "three in a cycle " + str(lines))
	harness.click_at(OWL_POINT)
	harness.screen().on_idle()
	runner.assert_true(harness.screen().talk.requested.size() == 4, "none while talking")
	harness.press(KEY_SPACE)
	harness.pick_up(0)
	harness.step(IDLE_TICKS)
	runner.assert_true(harness.screen().state == TALKING and harness.rules().carried() == 0, "a carried word stays")
	harness.press(KEY_SPACE)
	harness.screen().restart_idle()
	harness.screen().on_idle()
	harness.step(IDLE_TICKS / 2)
	harness.speak_until(WAITING)
	harness.step(IDLE_TICKS / 2)
	runner.assert_true(harness.screen().state != WAITING, "speech counts as idle time")

func _test_overlays(runner: Node, harness: PartOne.Harness) -> void:
	_settle(harness)
	harness.place(0)
	harness.speak_until(WAITING)
	harness.pick_up(harness.word_for(1, "X"))
	var carried = harness.rules().carried()
	var placed = harness.rules().placed(0)
	for way in ["board", "question", "picture"]:
		match way:
			"board":
				harness.ctrl_p()
			"question":
				harness.module.ask_to_leave()
				harness.step(CHANGE_TICKS)
			"picture":
				harness.click_at(PICTURE_POINT)
				harness.step(CHANGE_TICKS)
		runner.assert_true(not harness.module.flow.overlays().is_empty() and not harness.board().carried_actor.visible, way + " hides the word")
		if way == "picture":
			harness.module.flow.top_screen().handle_back()
		else:
			harness.module.close_overlay_and_resume()
		harness.step(CHANGE_TICKS)
		runner.assert_true(harness.module.flow.overlays().is_empty() and harness.board().carried_actor.visible, way + " brings it back")
		runner.assert_true(harness.rules().carried() == carried and harness.rules().placed(0) == placed and harness.rules().page() == 0, way + " changes nothing")
	harness.click_at(LIST_POINT)
	harness.place(1, "C" if harness.word_for(1, "C") != NOTHING else "S")
	harness.ctrl_p()
	runner.assert_true(harness.rules().placed(1) == NOTHING and harness.module.flow.top_screen() is RrfOptionsBoard and harness.playing_keys().size() <= 1, "the result, then the board")

func _test_board_exit(runner: Node, harness: PartOne.Harness) -> void:
	for choice in ["exit", "sign_in"]:
		_settle(harness)
		harness.ctrl_p()
		var board = harness.module.flow.top_screen() as RrfOptionsBoard
		board._finish(RrfOptionsRules.Result.SIGN_IN if choice == "sign_in" else RrfOptionsRules.Result.RETURN)
		harness.step(CHANGE_TICKS)
		if choice == "sign_in":
			runner.assert_true(harness.module.current_screen == "sign_in", "sign in")
		else:
			runner.assert_true(harness.module.current_screen == "travel" and harness.module.trip.destination == "hub", "the return movie " + harness.module.current_screen)
			harness.module.flow.base_screen().skip()
			harness.step(CHANGE_TICKS)

func _test_question(runner: Node, harness: PartOne.Harness) -> void:
	_enter(harness, true)
	for stage_name in ["greeting", "reward"]:
		var screen = harness.screen()
		if stage_name == "reward":
			harness.speak_until(WAITING)
			_finish_story(harness)
		var former = screen.state
		var queued = screen.talk.queue._items.size()
		harness.module.ask_to_leave()
		harness.step(CHANGE_TICKS)
		harness.module.close_overlay_and_resume()
		harness.step(CHANGE_TICKS)
		runner.assert_true(screen.state == former and screen.talk.queue._items.size() == queued - 1, "no goes on with the next clip in the " + stage_name)

func _touch(harness: PartOne.Harness, point: Vector2i, pressed: bool) -> void:
	var event = EngineTestSupport.mouse_press(Vector2(point))
	event.pressed = pressed
	event.device = InputEvent.DEVICE_ID_EMULATION
	harness.module.flow.handle_input(event)

func _tap(harness: PartOne.Harness, point: Vector2i) -> void:
	_touch(harness, point, true)
	_touch(harness, point, false)

func _beside_blank(harness: PartOne.Harness, blank: int, distance: int) -> Vector2i:
	var rect = harness.page().blank_rects[blank]
	return Vector2i(rect.get_center().x, rect.position.y - distance)

func _test_touch(runner: Node, harness: PartOne.Harness) -> void:
	_settle(harness)
	var word = harness.word_for(0, "X")
	_tap(harness, harness.word_point(word))
	runner.assert_true(harness.rules().carried() == word, "a tap picks up")
	_tap(harness, harness.blank_point(0))
	runner.assert_true(harness.rules().placed(0) == word, "a second tap places")
	harness.speak_until(WAITING)
	harness.click_at(harness.blank_point(0))
	harness.click_at(LIST_POINT)
	_touch(harness, harness.word_point(word), true)
	_touch(harness, harness.blank_point(0), false)
	runner.assert_true(harness.rules().placed(0) == word, "a drag places")
	harness.speak_until(WAITING)
	harness.click_at(harness.blank_point(0))
	harness.click_at(_beside_blank(harness, 0, 3))
	runner.assert_true(harness.rules().carried() == word, "the mouse stays exact")
	_tap(harness, _beside_blank(harness, 0, 3))
	runner.assert_true(harness.rules().placed(0) == word, "a tap may be beside the blank")
	harness.speak_until(WAITING)
	harness.click_at(harness.blank_point(0))
	harness.click_at(LIST_POINT)
	_touch(harness, harness.word_point(word), true)
	_touch(harness, LIST_POINT, false)
	runner.assert_true(harness.rules().carried() == NOTHING and harness.rules().is_listed(word), "a lift on the list puts back")
	_touch(harness, harness.word_point(word), true)
	_touch(harness, EMPTY_POINT, false)
	runner.assert_true(harness.rules().carried() == word, "a lift on the background keeps it")
