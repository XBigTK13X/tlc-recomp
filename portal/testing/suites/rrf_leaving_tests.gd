extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")

const SAVE_DIRECTORY = "user://test_rrf_leaving/"
const PACK_PATH = "res://retail/rrf.tlczip"
const PLAYER_NAME = "Amy"
const COUNTED_ACTIVITY = "picture_painting"
const SEED = 7
const CHANGE_TICKS = 2
const ANSWER_TICKS = 25

class CountingScreen:
	extends RrfScreen

	var calls: Array = []

	func finish_leaving(quitting: bool) -> void:
		calls.append(quitting)
		session().count_round("picture_painting")

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: RrfModule

	func _module() -> TlcShellModule:
		return module

	func top() -> TlcScreen:
		return module.flow.top_screen()

	func visit(screen_name: String) -> void:
		module.replace_screen(screen_name)
		step()

	func back() -> void:
		module.handle_back()
		step(CHANGE_TICKS)

	func ask() -> void:
		module.ask_to_leave()
		step(CHANGE_TICKS)

	func answer(keycode: Key) -> void:
		press(keycode)
		finish_voices()
		step(ANSWER_TICKS)

	func boxes() -> int:
		return module.flow.overlays().filter(func(screen): return screen is RrfQuestionBox).size()

	func sounding() -> int:
		return host.sound_pool.playing_handles().size()

	func saved() -> RrfSession:
		return RrfSession.load_from(SAVE_DIRECTORY, module.words().progress_clock())

func run(runner: Node) -> void:
	_test_rules(runner)
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	for test_name in [
		"_test_question", "_test_answers", "_test_songs", "_test_overlay_first", "_test_locks",
		"_test_shutdown", "_test_leaving_work", "_test_no_player",
	]:
		var harness = _open(runner)
		call(test_name, runner, harness)
		harness.stop()
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)

func _open(runner: Node) -> Harness:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var harness = Harness.new()
	harness.attach(runner, "rrf", ShellTestSupport.SharedPacks.open_path(PACK_PATH), SAVE_DIRECTORY, RrfAssets.NATIVE_SIZE)
	harness.module = RrfModule.new()
	harness.start_module()
	harness.module.random_pick.random.seed = SEED
	harness.module.session.create_profile(PLAYER_NAME)
	harness.module.session.sign_in(PLAYER_NAME)
	harness.module.session.clear_first_visit("hub")
	return harness

func _test_rules(runner: Node) -> void:
	var action = RrfLeaveRules.BackAction
	var expected = {
		"opening": [action.SCREEN, ""], "sign_in": [action.ASK, ""], "remove_name": [action.CLOSE, ""],
		"sign_in_notice": [action.CLOSE, ""], "hub": [action.ASK, ""], "travel": [action.SCREEN, ""],
		"hour_movie": [action.SCREEN, ""], "progress_clock": [action.ROUTE, "hub"], "progress_picture": [action.CLOSE, ""],
		"options": [action.SCREEN, ""], "yes_no": [action.CLOSE, ""], "finale": [action.SCREEN, ""],
		"picture_spelling": [action.ROUTE, "hub"], "week_days": [action.ROUTE, "hub"], "animal_map": [action.ROUTE, "hub"], "feelings": [action.ROUTE, "hub"],
		"treehouse": [action.ROUTE, "hub"], "store": [action.ROUTE, "hub"], "workshop": [action.ROUTE, "hub"], "studio": [action.ROUTE, "hub"],
		"missing_words": [action.ROUTE, "treehouse"], "word_blends": [action.ROUTE, "treehouse"],
		"word_problems": [action.ROUTE, "store"], "coin_counter": [action.ROUTE, "store"],
		"animal_riddles": [action.ROUTE, "workshop"], "board_measure": [action.ROUTE, "workshop"],
		"missing_notes": [action.ROUTE, "studio"], "picture_painting": [action.ROUTE, "studio"],
	}
	for screen_name in RrfModule.screen_names() + expected.keys():
		var found = RrfLeaveRules.back_action(screen_name)
		runner.assert_true([found.kind, found.target] == expected.get(screen_name), "back on " + screen_name)

func _test_question(runner: Node, harness: Harness) -> void:
	for screen_name in ["sign_in", "hub", "treehouse", "options"]:
		if screen_name == "options":
			harness.visit("hub")
			harness.press(KEY_SPACE)
			harness.module.show_screen("options")
			harness.step()
		else:
			harness.visit(screen_name)
			if screen_name == "sign_in":
				harness.module.session.sign_in(PLAYER_NAME)
		harness.ask()
		var box = harness.top()
		harness.ask()
		runner.assert_true(box is RrfQuestionBox and harness.top() == box and harness.boxes() == 1, screen_name + " asks once")
		harness.answer(KEY_N)
		runner.assert_true(harness.boxes() == 0, screen_name + " goes on after no")

func _test_answers(runner: Node, harness: Harness) -> void:
	harness.visit("hub")
	harness.press(KEY_SPACE)
	var screen = harness.top()
	var record = harness.module.session.record().duplicate(true)
	harness.back()
	harness.answer(KEY_N)
	runner.assert_true(harness.top() == screen and screen.state == RrfHubScreen.State.WAITING and harness.module.session.record() == record and harness.exit_count == 0, "no changes nothing")
	harness.back()
	harness.answer(KEY_Y)
	harness.step(ANSWER_TICKS)
	runner.assert_true(harness.exit_count == 1 and harness.saved().profile_names() == [PLAYER_NAME], "yes saves and leaves once")

func _test_songs(runner: Node, harness: Harness) -> void:
	harness.visit("hub")
	harness.press(KEY_SPACE)
	var former = harness.top().loop_handle
	harness.back()
	runner.assert_true(not harness.host.sound_pool.is_active(former), "the question stops the song")
	harness.answer(KEY_N)
	var again = harness.top().loop_handle
	runner.assert_true(again != former and harness.host.sound_pool.is_active(again), "the song starts again")
	harness.visit("sign_in")
	harness.back()
	harness.answer(KEY_N)
	runner.assert_true(harness.sounding() == 0, "a screen without a song stays silent")

func _test_overlay_first(runner: Node, harness: Harness) -> void:
	harness.visit("progress_clock")
	harness.module.show_screen("progress_picture")
	harness.step()
	harness.back()
	runner.assert_true(harness.module.flow.overlays().is_empty() and harness.module.current_screen == "progress_clock", "the overlay takes back first")
	harness.back()
	runner.assert_true(harness.module.current_screen == "hub", "then the screen")
	harness.ask()
	harness.back()
	harness.finish_voices()
	harness.step(ANSWER_TICKS)
	runner.assert_true(harness.module.current_screen == "hub" and harness.boxes() == 0 and harness.exit_count == 0, "back answers no")

func _test_locks(runner: Node, harness: Harness) -> void:
	harness.visit("hub")
	harness.press(KEY_SPACE)
	harness.click(Vector2(harness.top().hotspots.spot_rect("treehouse").get_center()))
	harness.module.handle_back()
	runner.assert_true(harness.top().state == RrfHubScreen.State.FAREWELL and not harness.module.has_pending_change() and harness.boxes() == 0, "back does nothing in the farewell")
	harness.module.session.delete_profile(PLAYER_NAME)
	harness.module.session.create_profile(PLAYER_NAME)
	harness.module.session.sign_in(PLAYER_NAME)
	harness.visit("sign_in")
	harness.module.session.sign_in(PLAYER_NAME)
	harness.visit("hub")
	runner.assert_true(harness.top().is_first_greeting, "the first visit voice is locked")
	harness.back()
	runner.assert_true(harness.boxes() == 1, "back asks in the locked first visit voice")

func _test_shutdown(runner: Node, harness: Harness) -> void:
	var screen = CountingScreen.new()
	screen.module = harness.module
	harness.module.flow.goto(screen)
	var calls = screen.calls
	harness.ask()
	harness.module.shutdown()
	harness.module.shutdown()
	runner.assert_true(calls == [true] and harness.saved().profiles[PLAYER_NAME] != null, "shutdown does the leaving work once, without an answer")

func _test_leaving_work(runner: Node, harness: Harness) -> void:
	var screen = CountingScreen.new()
	screen.module = harness.module
	harness.module.flow.goto(screen)
	var before = harness.module.session.rounds(COUNTED_ACTIVITY)
	var due = harness.module.session.due_hour()
	harness.ask()
	harness.answer(KEY_Y)
	var saved = harness.saved()
	saved.sign_in(PLAYER_NAME)
	runner.assert_true(screen.calls == [true] and saved.rounds(COUNTED_ACTIVITY) == before + 1, "the round counted by quitting is saved")
	runner.assert_true(saved.due_hour() >= due and harness.module.flow.overlays().all(func(overlay): return not overlay is RrfHourMovie) and harness.exit_count == 1, "no movie follows")

func _test_no_player(runner: Node, harness: Harness) -> void:
	harness.module.session.delete_profile(PLAYER_NAME)
	harness.module.session.save()
	harness.visit("sign_in")
	harness.back()
	harness.answer(KEY_Y)
	runner.assert_true(harness.exit_count == 1 and harness.saved().profile_names().is_empty(), "leaving sign-in creates no profile")
