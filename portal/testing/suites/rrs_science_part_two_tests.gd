extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const ScienceTests = preload("res://testing/suites/rrs_science_tests.gd")
const OverlaySupport = preload("res://testing/suites/rrs_overlay_test_support.gd")

const SAVE_DIRECTORY = "user://test_rrs_science_part_two/"
const CLIP_LIMIT = 10

static func run(runner: Node) -> void:
	if not FileAccess.file_exists(ScienceTests.PACK_PATH):
		print("SKIP: no retail pack at " + ScienceTests.PACK_PATH)
		return
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var harness = ScienceTests.Harness.new()
	harness.attach(runner, "rrs", ShellTestSupport.SharedPacks.open_path(ScienceTests.PACK_PATH), SAVE_DIRECTORY, RrsAssets.NATIVE_SIZE)
	harness.module = RrsModule.new()
	harness.start_module()
	_test_opening(runner, harness)
	_test_ending_a_list(runner, harness)
	_test_helper(runner, harness)
	_test_reading(runner, harness)
	_test_idle(runner, harness)
	_test_music_and_leaving(runner, harness)
	_test_overlays(runner, harness)
	harness.stop()
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)

static func _sounds(entries: Array) -> Array:
	return entries.filter(func(entry): return entry.has("sound")).map(func(entry): return str(entry.sound))

static func _list(screen: RrsScienceScreen, field: String) -> Array:
	return _sounds(screen.table[field][screen.level])

static func _enter(harness: ScienceTests.Harness, room: int = 0) -> RrsScienceScreen:
	harness.enter_room(room)
	harness.show_board()
	return harness.screen()

static func _start(harness: ScienceTests.Harness, room: int = 0) -> RrsScienceScreen:
	var screen = _enter(harness, room)
	harness.run_milliseconds(RrsScienceScreen.STEP_MILLISECONDS + ScienceTests.STEP_MILLISECONDS)
	return screen

static func _next_step(harness: ScienceTests.Harness) -> void:
	harness.run_milliseconds(RrsScienceScreen.STEP_MILLISECONDS + ScienceTests.STEP_MILLISECONDS)

static func _hear_all(harness: ScienceTests.Harness) -> Array:
	var queue = harness.screen().talker.line_queue
	var heard: Array = []
	for ii in CLIP_LIMIT:
		if not queue.is_running():
			break
		heard.append(queue.current_key)
		harness.finish_voices()
		harness.run_milliseconds(ScienceTests.STEP_MILLISECONDS)
	return heard

static func _quiet(harness: ScienceTests.Harness, room: int = 0) -> RrsScienceScreen:
	var screen = _start(harness, room)
	_hear_all(harness)
	return screen

static func _test_opening(runner: Node, harness: ScienceTests.Harness) -> void:
	for room in ScienceTests.ROOMS:
		var screen = _enter(harness, room)
		runner.assert_true(not screen.talker.line_queue.is_running() and not screen.board.buttons_on, "room %d is silent and dim before the first step" % room)
		_next_step(harness)
		runner.assert_eq(screen.talker.line_queue.current_key, _list(screen, RrsAssets.SCIENCE_FIELD_SHORT_LINES)[0], "room %d starts with the short list" % room)
		runner.assert_true(not screen.board.buttons_on, "room %d buttons are dim during the list" % room)
		runner.assert_eq(_hear_all(harness), _list(screen, RrsAssets.SCIENCE_FIELD_SHORT_LINES), "room %d hears the short list" % room)
		runner.assert_true(screen.board.buttons_on and screen.talker.line_queue.lips.is_running() == false, "room %d buttons are ready, no mouth moves" % room)

static func _test_ending_a_list(runner: Node, harness: ScienceTests.Harness) -> void:
	for spot in [ScienceTests.LEFT_CORNER, ScienceTests.BOOK_SPOT, ScienceTests.OUTSIDE_SPOT, ScienceTests.HELPER_SPOT]:
		var screen = _start(harness)
		harness.click(spot)
		harness.step(2)
		runner.assert_true(harness.screen() == screen and screen.state == RrsScienceScreen.State.WAITING, "a click at %s during a list stays" % spot)
		runner.assert_true(not screen.talker.is_listing() and not screen.talker.is_reading() and screen.board.buttons_on, "a click at %s only ends the list" % spot)
	var screen = _start(harness)
	harness.click(ScienceTests.OUTSIDE_SPOT)
	harness.click(ScienceTests.LEFT_CORNER)
	runner.assert_eq(screen.state, RrsScienceScreen.State.PRESSING, "the next click works")
	screen = _start(harness)
	harness.press(KEY_LEFT)
	runner.assert_true(screen.state == RrsScienceScreen.State.PRESSING and not screen.talker.is_listing(), "an arrow ends the list and answers")
	screen = _start(harness)
	harness.click(ScienceTests.READ_SPOT)
	runner.assert_true(not screen.talker.is_listing() and screen.talker.is_reading() and screen.board.buttons_on, "the read button ends the list and reads")

static func _test_helper(runner: Node, harness: ScienceTests.Harness) -> void:
	var screen = _quiet(harness)
	var board = screen.board
	for field in [RrsAssets.SCIENCE_FIELD_LONG_LINES, RrsAssets.SCIENCE_FIELD_SHORT_LINES]:
		harness.click(ScienceTests.HELPER_SPOT)
		harness.click(ScienceTests.HELPER_SPOT)
		runner.assert_true(screen.talker.help_due, "a second press before the list does nothing")
		_next_step(harness)
		harness.run_milliseconds(500)
		var open_cel = board.helper.picture().shown_event.code
		runner.assert_eq(_hear_all(harness), _list(screen, field), "the helper takes turns: %s" % field)
		harness.run_milliseconds(ScienceTests.STEP_MILLISECONDS)
		runner.assert_true(board.helper.picture().shown_event.code != open_cel, "the helper is open in the list and closed after it")
	runner.assert_eq(screen.round_state.earned, 0, "help costs nothing")
	harness.press(KEY_F1)
	_next_step(harness)
	runner.assert_eq(screen.talker.line_queue.current_key, _list(screen, RrsAssets.SCIENCE_FIELD_LONG_LINES)[0], "F1 is the helper")
	harness.press(KEY_F1)
	_next_step(harness)
	runner.assert_eq(screen.talker.line_queue.current_key, _list(screen, RrsAssets.SCIENCE_FIELD_SHORT_LINES)[0], "F1 during a list starts the other one")

static func _test_reading(runner: Node, harness: ScienceTests.Harness) -> void:
	var screen = _quiet(harness, 4)
	var talker = screen.talker
	var key = str(screen.table[RrsAssets.SCIENCE_FIELD_READINGS][screen.level][screen.round_state.section() - 1])
	harness.click(ScienceTests.BOOK_SPOT)
	runner.assert_true(talker.reading_key == key and talker.is_reading(), "the book reads the shown section")
	var handle = talker.reading_handle
	harness.click(ScienceTests.BOOK_SPOT)
	runner.assert_eq(talker.reading_handle, handle, "a second click on the book does not start it again")
	var resting = screen.board.read_button.picture().shown_event.code
	harness.click(ScienceTests.READ_SPOT)
	runner.assert_true(talker.reading_handle != handle and talker.is_reading(), "the read button starts it again")
	harness.run_milliseconds(175)
	runner.assert_true(screen.board.read_button.picture().shown_event.code != resting, "the read button goes down")
	harness.run_milliseconds(500)
	runner.assert_eq(screen.board.read_button.picture().shown_event.code, resting, "and up again")
	harness.click(Vector2(screen.board.left_rect.get_center()))
	runner.assert_true(screen.state == RrsScienceScreen.State.PRESSING and not talker.is_reading(), "a button answers during a reading and stops it")

static func _test_idle(runner: Node, harness: ScienceTests.Harness) -> void:
	var screen = _quiet(harness)
	var talker = screen.talker
	var almost = RrsScienceTalker.IDLE_MILLISECONDS - 500
	var closed_cel = screen.board.helper.picture().shown_event.code
	for field in [RrsAssets.SCIENCE_FIELD_LONG_LINES, RrsAssets.SCIENCE_FIELD_SHORT_LINES]:
		harness.run_milliseconds(almost)
		runner.assert_true(not talker.line_queue.is_running(), "no idle line before 60 s")
		harness.run_milliseconds(1000)
		runner.assert_eq(talker.line_queue.current_key, _list(screen, field)[0], "the idle list is %s" % field)
		runner.assert_eq(screen.board.helper.picture().shown_event.code, closed_cel, "the helper stays closed")
		_hear_all(harness)
	for input in ["key", "click"]:
		harness.run_milliseconds(almost)
		if input == "key":
			harness.press(KEY_SHIFT)
		else:
			harness.click(ScienceTests.BOOK_SPOT)
		harness.run_milliseconds(1000)
		runner.assert_true(not talker.line_queue.is_running(), "a %s restarts the idle time" % input)
	harness.run_milliseconds(almost)
	harness.answer(true)
	harness.run_milliseconds(1000)
	runner.assert_true(not talker.line_queue.is_running(), "a new passage restarts the idle time")
	harness.module.show_screen("options")
	harness.step(2)
	harness.run_milliseconds(2 * RrsScienceTalker.IDLE_MILLISECONDS)
	runner.assert_true(not talker.line_queue.is_running() and talker.idle_milliseconds < 2000, "the idle time stands still under an overlay")
	harness.module.close_overlay()
	harness.step(2)
	harness.leave_board()
	harness.show_board()
	screen = harness.screen()
	_next_step(harness)
	runner.assert_eq(screen.talker.line_queue.current_key, _list(screen, RrsAssets.SCIENCE_FIELD_SHORT_LINES)[0], "coming back starts with the short list")

static func _test_music_and_leaving(runner: Node, harness: ScienceTests.Harness) -> void:
	for room in [0, 4, 8]:
		var screen = _start(harness, room)
		var player = harness.host.use_music_player()
		runner.assert_true(not screen.talker.music_started, "room %d no music during the first list" % room)
		_hear_all(harness)
		runner.assert_true(player.current_key() == str(screen.level_row.music) and player.is_looping() and not player.is_paused(), "room %d music loops after the list" % room)
	harness.module.toggle_music()
	runner.assert_true(harness.host.use_music_player().is_paused(), "the music setting turns it off")
	harness.module.toggle_music()
	harness.click(ScienceTests.BOOK_SPOT)
	var reading = harness.screen().talker.reading_key
	harness.leave_board()
	runner.assert_true(harness.on_room() and harness.host.use_music_player().is_idle(), "the music is gone in the room")
	runner.assert_true(not harness.module.sound_handles.has(reading), "the reading stops on leaving")
	var screen = _quiet(harness)
	harness.answer(true)
	harness.module.show_screen("options")
	harness.step(2)
	var options = harness.module.flow.top_screen() as RrsOptions
	harness.click(Vector2(OverlaySupport.Harness.new().point_on(options.control_actor(RrsOptions.CHANGE_PLAYER))))
	for ii in CLIP_LIMIT:
		harness.finish_voices()
		harness.run_milliseconds(500)
		harness.step(2)
	runner.assert_true(harness.module.flow.base_screen() is RrsSignInScreen, "change player opens sign in")
	runner.assert_true(not harness.module.session.unfinished.has(RrsModule.SCIENCE_SCREEN), "the unfinished round is dropped")
	runner.assert_true(not is_instance_valid(screen) or screen.state == RrsScienceScreen.State.LEFT, "the board is left")

static func _test_overlays(runner: Node, harness: ScienceTests.Harness) -> void:
	var screen = _start(harness)
	var key = screen.talker.line_queue.current_key
	harness.module.show_screen("quit_question")
	harness.step(2)
	runner.assert_true(screen.talker.line_queue.is_suspended(), "an overlay suspends the line")
	harness.module.close_overlay()
	harness.step(2)
	harness.run_milliseconds(ScienceTests.STEP_MILLISECONDS)
	runner.assert_eq(screen.talker.line_queue.current_key, key, "the line goes on afterwards")
	_hear_all(harness)
	harness.click(ScienceTests.BOOK_SPOT)
	harness.module.show_screen("quit_question")
	harness.step(2)
	harness.module.close_overlay()
	harness.step(2)
	harness.run_milliseconds(ScienceTests.STEP_MILLISECONDS)
	runner.assert_true(not screen.talker.is_reading(), "a reading does not go on")
