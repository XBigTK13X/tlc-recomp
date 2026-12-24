extends RefCounted

const PartOne = preload("res://testing/suites/rrf_picture_painting_tests.gd")
const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const State = RrfPicturePaintingScreen.State

const SAVE_DIRECTORY = "user://test_rrf_picture_painting_two/"
const SCREEN_NAME = "picture_painting"
const OTHER_ACTIVITY = "missing_notes"
const SEED = 67
const CHANGE_TICKS = 3
const ANSWER_TICKS = 30
const CHATTER_TICKS = 15
const IDLE_TICKS = 500
const QUIET_TICKS = 100000
const CANVAS_MIDDLE = Vector2i(170, 194)
const AWAY = Vector2i(330, 20)

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PartOne.PACK_PATH):
		print("SKIP: no retail pack at " + PartOne.PACK_PATH)
		return
	for test_name in [
		"_test_first_visit", "_test_later_greeting", "_test_shows", "_test_cut_shows", "_test_help", "_test_chatter",
		"_test_idle", "_test_farewells", "_test_hour_movie", "_test_completion", "_test_finale", "_test_board",
		"_test_quit", "_test_overlays", "_test_progress_picture", "_test_touch",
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
	harness.module.session.create_profile(PartOne.PLAYER_NAME)
	harness.module.session.sign_in(PartOne.PLAYER_NAME)
	return harness

func _enter(harness: PartOne.Harness, hour: int = 12) -> void:
	harness.module.session.clear_first_visit(SCREEN_NAME)
	if hour > 0:
		harness.module.session.mark_hour_shown(hour)
	harness.arrive()

func _start(harness: PartOne.Harness, is_first: bool) -> void:
	if not is_first:
		harness.module.session.clear_first_visit(SCREEN_NAME)
	harness.module.session.mark_hour_shown(12)
	harness.module.replace_screen(SCREEN_NAME)
	harness.step(CHANGE_TICKS)

func _hush(harness: PartOne.Harness) -> void:
	harness.screen().talk.cut()
	harness.screen()._chatter_ticks = QUIET_TICKS
	harness.screen().talk.requested.clear()

func _count(harness: PartOne.Harness, activity: String, rounds: int) -> void:
	for ii in rounds:
		harness.module.session.count_round(activity)

func _movie(harness: PartOne.Harness) -> RrfHourMovie:
	for overlay in harness.module.flow.overlays():
		if overlay is RrfHourMovie:
			return overlay
	return null

func _end_movie(harness: PartOne.Harness) -> void:
	_movie(harness).movie_player.skip()
	harness.step(CHANGE_TICKS)

func _ctrl_p(harness: PartOne.Harness) -> void:
	var chord = EngineTestSupport.key_press(KEY_P)
	chord.ctrl_pressed = true
	harness.module.flow.handle_input(chord)
	harness.step(CHANGE_TICKS)

func _line(harness: PartOne.Harness, field: String) -> String:
	return str(harness.table()[field])

func _test_first_visit(runner: Node, harness: PartOne.Harness) -> void:
	_start(harness, true)
	var screen = harness.screen()
	var requested = screen.talk.requested
	runner.assert_true(harness.state() == State.GREETING and requested[0] == _line(harness, "turn_to_player") and requested[1] == _line(harness, "first_visit_opening"), "the first greeting")
	runner.assert_true(requested.has(str(harness.table().tour.tools)) and requested[-1] == _line(harness, "turn_back"), "with the tour")
	var queued = screen.talk.queue._items.size()
	harness.click_spot("tool_0")
	harness.click_spot("exit")
	harness.key(KEY_ESCAPE)
	harness.key(KEY_A)
	_ctrl_p(harness)
	runner.assert_true(harness.state() == State.GREETING and harness.rules().held() == RrfPicturePaintingRules.NOTHING and screen.talk.queue._items.size() >= queued - 1, "input does nothing")
	runner.assert_true(screen.cursor_at(harness.center("exit")) == RrfAssets.CursorNumber.ARROW and harness.module.flow.overlays().is_empty(), "no exit cursor and no board")
	harness.module.ask_to_leave()
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.is_asking(), "the question works")
	harness.key(KEY_N)
	harness.finish_voices()
	harness.step(ANSWER_TICKS)
	runner.assert_true(harness.wait() and not harness.module.session.is_first_visit(SCREEN_NAME), "the flag is cleared")

func _test_later_greeting(runner: Node, harness: PartOne.Harness) -> void:
	_start(harness, false)
	runner.assert_true(harness.state() == State.GREETING and harness.screen().talk.requested.size() == 3, "the later greeting")
	harness.click_spot("tool_0")
	runner.assert_true(harness.state() == State.WAITING and harness.rules().held() == RrfPicturePaintingRules.THIN, "cut, and the tool taken")
	_start(harness, false)
	harness.key(KEY_A)
	runner.assert_true(harness.state() == State.WAITING and not harness.screen().talk.is_speaking(), "a letter only cuts")

func _show(harness: PartOne.Harness, show: String) -> void:
	var speech: Array[Dictionary] = [{"show": show}]
	_hush(harness)
	harness.screen().talk.say(speech)

func _raised(board: RrfPicturePaintingBoard) -> Array:
	return range(8).filter(func(color): return not board.raised_actors[color].drawn_cels.is_empty())

func _test_shows(runner: Node, harness: PartOne.Harness) -> void:
	_enter(harness)
	var board = harness.board()
	_show(harness, RrfPicturePaintingSpeeches.SHOW_SLOTS)
	for slot in 4:
		runner.assert_true(not board.lit_actors[slot].drawn_cels.is_empty() and board.mark_actor.drawn_cels.is_empty() == (slot == 0), "slot " + str(slot) + " lit")
		harness.step(5)
	runner.assert_true(board.lit_actors.all(func(actor): return actor.drawn_cels.is_empty()) and not board.mark_actor.drawn_cels.is_empty(), "slots back")
	var rest = board.tool_actors.map(func(actor): return actor.drawn_cels[0].position)
	_show(harness, RrfPicturePaintingSpeeches.SHOW_TOOLS)
	for tool_number in [0, 1, 3, 2]:
		runner.assert_true(harness.last_effect() == str(harness.table().tool_take_sounds[tool_number]), "tool " + str(tool_number))
		harness.step(5)
	runner.assert_true(board.tool_actors.map(func(actor): return actor.drawn_cels[0].position) == rest, "tools back")
	_show(harness, RrfPicturePaintingSpeeches.SHOW_COLORS)
	for color in 8:
		runner.assert_true(_raised(board) == [color] and harness.last_effect() == str(harness.table().color_sounds[color]), "color " + str(color))
		harness.step(3)
	runner.assert_true(_raised(board) == [5], "the chosen color back")
	var effects = harness.screen().effects
	effects.clear()
	_show(harness, RrfPicturePaintingSpeeches.SHOW_ARROWS)
	harness.step(12)
	var sounds: Array = harness.table().arrow_sounds
	runner.assert_true(effects.size() == 12 and effects[0] == str(sounds[1]) and effects[1] == str(sounds[0]) and harness.rules().stamp() == 0, "arrows")
	runner.assert_true(not harness.screen().talk.is_speaking(), "the shows end")

func _test_cut_shows(runner: Node, harness: PartOne.Harness) -> void:
	_enter(harness)
	var board = harness.board()
	var rest = board.tool_actors.map(func(actor): return actor.drawn_cels[0].position)
	for show in ["slots", "tools", "colors", "arrows"]:
		_show(harness, show)
		harness.screen().state = State.SPEAKING
		harness.step(7)
		harness.key(KEY_A)
		runner.assert_true(board.lit_actors.all(func(actor): return actor.drawn_cels.is_empty()) and not board.mark_actor.drawn_cels.is_empty() and _raised(board) == [5] and board.tool_actors.map(func(actor): return actor.drawn_cels[0].position) == rest, "cut " + show)

func _test_help(runner: Node, harness: PartOne.Harness) -> void:
	_enter(harness)
	_hush(harness)
	harness.click_spot("pierre")
	var requested = harness.screen().talk.requested
	runner.assert_true(harness.state() == State.SPEAKING and requested.has(_line(harness, "help_opening")) and requested.has(str(harness.table().tour.colors)), "the tour")
	harness.click_spot("tool_0")
	requested.clear()
	harness.click_spot("pierre")
	runner.assert_true(requested.size() == 3 and harness.table().hand_full.map(func(clip): return str(clip)).has(requested[1]), "a glance with a tool in the hand")

func _test_chatter(runner: Node, harness: PartOne.Harness) -> void:
	_enter(harness)
	var talk = harness.screen().talk
	harness.step()
	runner.assert_true(talk.is_speaking() and harness.state() == State.WAITING, "at once after the greeting")
	harness.click_spot("tool_1")
	harness.tap(CANVAS_MIDDLE)
	runner.assert_true(talk.is_speaking() and harness.painted_count() > 0, "painting under it")
	harness.click_spot("slot_1")
	runner.assert_true(talk.queue._items.size() >= 4, "a speech waits behind it")
	harness.wait()
	while talk.is_speaking():
		harness.finish_voices()
		harness.step()
	var ticks = 0
	while not talk.is_speaking() and ticks < QUIET_TICKS:
		harness.step()
		ticks += 1
	runner.assert_true(ticks == CHATTER_TICKS, "after " + str(ticks) + " ticks")

func _test_idle(runner: Node, harness: PartOne.Harness) -> void:
	_enter(harness)
	_hush(harness)
	harness.screen().restart_idle()
	harness.step(IDLE_TICKS - 1)
	var requested = harness.screen().talk.requested
	runner.assert_true(requested.is_empty(), "not before 500 ticks")
	harness.step()
	runner.assert_true(requested.has(_line(harness, "glance")) and harness.state() == State.WAITING, "idle")

func _farewell(harness: PartOne.Harness) -> Array:
	_hush(harness)
	harness.click_spot("exit")
	return harness.screen().talk.requested.duplicate()

func _test_farewells(runner: Node, harness: PartOne.Harness) -> void:
	_enter(harness)
	runner.assert_true(_farewell(harness) == [_line(harness, "turn_to_player")], "the turn alone")
	runner.assert_true(harness.state() == State.FAREWELL and harness.screen().cursor_at(harness.center("exit")) == RrfAssets.CursorNumber.ARROW, "farewell")
	harness.until_left()
	runner.assert_true(harness.module.current_screen == "studio", "leaves when over")
	_enter(harness)
	harness.dot(1, CANVAS_MIDDLE)
	var picture = harness.canvas().serialize()
	runner.assert_true(_farewell(harness)[1] == str(harness.table().new_picture_farewells[0]), "a new picture")
	runner.assert_true(harness.module.session.painting(0) == picture, "saved when it starts")
	harness.tap(AWAY)
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.current_screen == "studio", "a click leaves at once")
	_enter(harness)
	harness.click_spot("slot_1")
	harness.wait()
	runner.assert_true(harness.table().farewells.map(func(clip): return str(clip)).has(_farewell(harness)[1]), "another slot was opened")
	harness.key(KEY_A)
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.current_screen == "studio", "a letter leaves at once")

func _test_hour_movie(runner: Node, harness: PartOne.Harness) -> void:
	_count(harness, OTHER_ACTIVITY, 3)
	_enter(harness, 0)
	harness.dot(1, CANVAS_MIDDLE)
	harness.click_spot("slot_1")
	harness.step()
	runner.assert_true(_movie(harness) != null and harness.rules().slot() == 0, "the movie before the new slot")
	_end_movie(harness)
	runner.assert_true(harness.rules().slot() == 1 and harness.state() == State.SPEAKING and harness.module.session.progress().hour_shown() == 1, "then the new slot")
	_count(harness, OTHER_ACTIVITY, 3)
	harness.wait()
	harness.dot(1, CANVAS_MIDDLE)
	_farewell(harness)
	runner.assert_true(_movie(harness) == null, "not before the farewell ends")
	harness.click_spot("exit")
	harness.step(CHANGE_TICKS)
	runner.assert_true(_movie(harness) != null, "the movie after it")
	_end_movie(harness)
	runner.assert_true(harness.module.current_screen == "studio", "then the studio")

func _test_completion(runner: Node, harness: PartOne.Harness) -> void:
	_count(harness, SCREEN_NAME, 2)
	_enter(harness)
	harness.dot(1, CANVAS_MIDDLE)
	var talk = harness.screen().talk
	_hush(harness)
	harness.click_spot("slot_1")
	runner.assert_true(not talk.requested.has("5010"), "not at three rounds")
	harness.wait()
	harness.dot(1, CANVAS_MIDDLE)
	_hush(harness)
	harness.click_spot("slot_2")
	runner.assert_true(talk.requested.slice(0, 3) == ["5010", "5011", _line(harness, "slot_sound")], "before the slot " + str(talk.requested))
	harness.wait()
	harness.dot(1, CANVAS_MIDDLE)
	runner.assert_true(not _farewell(harness).has("5010"), "not on leaving")

func _test_finale(runner: Node, harness: PartOne.Harness) -> void:
	for is_leaving in [false, true]:
		harness.module.session.delete_profile(PartOne.PLAYER_NAME)
		harness.module.session.create_profile(PartOne.PLAYER_NAME)
		harness.module.session.sign_in(PartOne.PLAYER_NAME)
		for rule in harness.module.session.clock_table.activities:
			_count(harness, rule.activity, int(rule.rounds) - (1 if rule.activity == SCREEN_NAME else 0))
		_enter(harness, 11)
		harness.dot(1, CANVAS_MIDDLE)
		var slot = harness.rules().slot()
		if is_leaving:
			harness.click_spot("exit")
			harness.click_spot("exit")
		else:
			harness.click_spot("slot_" + str((slot + 1) % 4))
		harness.step(CHANGE_TICKS)
		_end_movie(harness)
		runner.assert_true(harness.module.current_screen == "finale" and not harness.module.session.painting(slot).is_empty(), "finale, leaving " + str(is_leaving))

func _test_board(runner: Node, harness: PartOne.Harness) -> void:
	_enter(harness)
	harness.click_spot("tool_1")
	harness.tap(CANVAS_MIDDLE)
	var picture = harness.canvas().serialize()
	harness.click_spot("rack")
	harness.click_spot("tool_0")
	harness.click_spot("slot_0")
	var queued = harness.screen().talk.queue._items.size()
	_ctrl_p(harness)
	var board = harness.module.flow.top_screen() as RrfOptionsBoard
	runner.assert_true(board != null and harness.screen().talk.queue._items.is_empty(), "through a cut")
	board._finish(RrfOptionsRules.Result.STAY)
	harness.step(CHANGE_TICKS)
	runner.assert_true(queued > 0 and harness.canvas().serialize() == picture and harness.rules().held() == RrfPicturePaintingRules.THIN and harness.screen().hand.actor.visible, "canvas and hand are kept")
	for choice in [RrfOptionsRules.Result.SIGN_IN, RrfOptionsRules.Result.RETURN]:
		harness.module.session.delete_profile(PartOne.PLAYER_NAME)
		harness.module.session.create_profile(PartOne.PLAYER_NAME)
		harness.module.session.sign_in(PartOne.PLAYER_NAME)
		_count(harness, OTHER_ACTIVITY, 3)
		_enter(harness, 0)
		harness.dot(1, CANVAS_MIDDLE)
		_ctrl_p(harness)
		(harness.module.flow.top_screen() as RrfOptionsBoard)._finish(choice)
		harness.step(CHANGE_TICKS)
		var session = harness.module.session
		runner.assert_true(_movie(harness) != null and session.rounds(SCREEN_NAME) == 1 and not session.painting(harness.module.painting_slot).is_empty(), "saved, counted, the movie")
		_end_movie(harness)
		var target = "sign_in" if choice == RrfOptionsRules.Result.SIGN_IN else "travel"
		runner.assert_true(harness.module.current_screen == target, "then " + target)

func _test_quit(runner: Node, harness: PartOne.Harness) -> void:
	_enter(harness)
	harness.dot(1, CANVAS_MIDDLE)
	_farewell(harness)
	harness.module.ask_to_leave()
	harness.step(CHANGE_TICKS)
	harness.key(KEY_Y)
	harness.finish_voices()
	harness.step(ANSWER_TICKS)
	var session = harness.module.session
	runner.assert_true(harness.exit_count == 1 and session.rounds(SCREEN_NAME) == 1 and not session.painting(harness.module.painting_slot).is_empty(), "saved and counted once")

func _test_overlays(runner: Node, harness: PartOne.Harness) -> void:
	_enter(harness)
	harness.click_spot("tool_2")
	harness.click_at(CANVAS_MIDDLE)
	harness.step()
	harness.module.ask_to_leave()
	harness.step(CHANGE_TICKS)
	var painted = harness.painted_count()
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.painted_count() == painted and not harness.screen().hand.actor.visible, "the fill waits")
	harness.key(KEY_N)
	harness.finish_voices()
	harness.step(ANSWER_TICKS)
	runner.assert_true(harness.painted_count() > painted, "and goes on")

func _test_progress_picture(runner: Node, harness: PartOne.Harness) -> void:
	_enter(harness)
	harness.dot(1, CANVAS_MIDDLE)
	harness.click_spot("slot_1")
	harness.wait()
	harness.dot(1, CANVAS_MIDDLE)
	harness.click_spot("slot_2")
	harness.wait()
	harness.click_spot("tool_0")
	var node = harness.canvas().node
	harness.click_spot("progress")
	harness.step(CHANGE_TICKS)
	runner.assert_true(not harness.module.flow.overlays().is_empty() and harness.module.session.rounds(SCREEN_NAME) == harness.module.session.saved_painting_slots().size(), "the count follows the saved slots")
	harness.tap(AWAY)
	harness.finish_voices()
	harness.step(ANSWER_TICKS)
	runner.assert_true(harness.module.flow.overlays().is_empty() and harness.canvas().node == node and harness.screen().hand.actor.visible, "canvas and hand are back")

func _test_touch(runner: Node, harness: PartOne.Harness) -> void:
	_enter(harness)
	harness.click_spot("tool_1")
	harness.tap(CANVAS_MIDDLE)
	var painted = harness.painted_count()
	harness.click_spot("rack")
	harness.click_spot("window")
	harness.tap(CANVAS_MIDDLE + Vector2i(60, 40))
	runner.assert_true(painted > 0 and harness.painted_count() > painted and harness.rules().held() == RrfPicturePaintingRules.NOTHING, "tap and paint, tap and print")
