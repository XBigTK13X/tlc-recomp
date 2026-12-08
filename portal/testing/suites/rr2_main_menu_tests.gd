extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const ErrorCounter = preload("res://testing/suites/error_counter.gd")
const PACK_PATH = "res://retail/rr2.tlczip"
const SAVE_DIRECTORY = "user://test_rr2_main_menu/"
const MAIN_MENU_SCREEN = "res://game/rr2/screen/rr2_main_menu_screen.gd"
const TRAIN_RIDE_SCREEN = "res://game/rr2/screen/rr2_train_ride_screen.gd"
const PLACEHOLDER_SCREEN = "res://game/rr2/screen/rr2_placeholder_screen.gd"
const WORD_MINE_SCREEN = "res://game/rr2/word_mine/word_mine_screen.gd"
const VOWEL_POND_SCREEN = "res://game/rr2/vowel_pond/vowel_pond_screen.gd"
const MATCH_INTRO_SCREEN = "res://game/rr2/match/match_intro_screen.gd"
const ACTIVITY_SCREENS = {"word_mine": WORD_MINE_SCREEN, "vowel_pond": VOWEL_POND_SCREEN, "match": MATCH_INTRO_SCREEN}
const ACTIVITY_TITLE_SOUNDS = {"word_mine": Rr2Assets.WORD_MINE_TITLE_SOUNDS[0], "vowel_pond": Rr2Assets.VOWEL_POND_TITLE_SOUND, "match": Rr2Assets.MATCH_INTRO_SOUND}
const QUIT_DIALOG = "res://game/rr2/overlay/rr2_quit_dialog.gd"
const SIGN_IN_SCREEN = "res://game/rr2/screen/sign_in_screen.gd"
const PROFILE_NAME = "Amy"
const SIGN_POINTS = [Vector2(165, 90), Vector2(337, 90), Vector2(165, 200), Vector2(337, 200)]
const SHARED_EDGE_POINT = Vector2(284, 200)
const SIGN_KEYS = [KEY_1, KEY_2, KEY_3, KEY_4]
const RABBIT_POINT = Vector2(250, 290)
const MOUSE_POINT = Vector2(60, 270)
const EMPTY_POINT = Vector2(20, 20)
const QUIT_YES_POINT = Vector2(150, 190)
const QUIT_NO_POINT = Vector2(320, 190)
const TOUR_RABBIT_TRACKS = [1, 0, 2, 7, 4, 3, 8, 6, 0, 0, 0]
const TOUR_MOUSE_TRACKS = [0, 1, 1, 1, 1, 1, 1, 1, 2, 2, 2]
const TOUR_SIGNS = [-1, -1, -1, 0, 1, 2, 3, -1, -1, -1, -1]
const TOUR_PAUSE_TICKS = [0, 0, 0, 5, 0, 5, 0, 4, 0, 0, 0]
const HELP_MOUSE_TRACKS = [3, 3, 4, 5]
const IDLE_WAIT_TICKS = 50
const GREETING_TICK_RANGE = Vector2i(13, 19)
const RIDE_TICK_RANGE = Vector2i(22, 28)
const TICK_LIMIT = 200

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: Rr2Module

	func _module() -> TlcShellModule:
		return module

func run(runner: Node) -> void:
	_test_rules(runner)
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	var counter = ErrorCounter.new()
	OS.add_logger(counter)
	_test_tour_and_idle(runner)
	_test_return_entries(runner)
	_test_activities(runner)
	_test_cancel_and_skip(runner)
	_test_control_panel_and_help(runner)
	_test_quit_and_dead_keys(runner)
	await runner.get_tree().process_frame
	OS.remove_logger(counter)
	var errors = counter.messages.filter(func(message): return not message.begins_with("FAIL: "))
	runner.assert_true(errors.is_empty(), "the RR2 main menu logs no errors " + str(errors))

func _test_rules(runner: Node) -> void:
	var modes = [Rr2MainMenuRules.entry_mode(false, false), Rr2MainMenuRules.entry_mode(false, true), Rr2MainMenuRules.entry_mode(true, true), Rr2MainMenuRules.entry_mode(true, false)]
	var entry = Rr2MainMenuRules.EntryMode
	runner.assert_true(modes == [entry.TOUR, entry.TOUR, entry.GREETING, entry.SILENT], "the entry mode follows the two run flags")

func _menu(runner: Node, tour_heard: bool = false, visited: bool = false, speech: bool = true) -> Harness:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var session = Rr2Session.load_from(SAVE_DIRECTORY)
	session.create_profile(PROFILE_NAME)
	session.set_speech_enabled(PROFILE_NAME, speech)
	session.mark_control_panel_opened(PROFILE_NAME)
	session.save()
	var harness = Harness.new()
	harness.attach(runner, "rr2", TlcPack.open_path(PACK_PATH), SAVE_DIRECTORY)
	harness.module = Rr2Module.new()
	harness.start_module()
	harness.finishes_sounds = false
	harness.module.sign_in(PROFILE_NAME)
	harness.module.menu_tour_heard = tour_heard
	harness.module.menu_visited = visited
	harness.module.show_main_menu()
	harness.step()
	return harness

func _screen(harness: Harness):
	return harness.module.flow.base_screen()

func _playing(harness: Harness) -> String:
	return harness.host.sound.current_key() if harness.host.sound.is_playing() else ""

func _finish_line(harness: Harness) -> void:
	harness.host.sound.notify_playback_finished()
	harness.step()

func _ticks_until_playing(harness: Harness, key: String) -> int:
	return harness.step_until(func(): return _playing(harness) == key, TICK_LIMIT)

func _highlight_index(menu) -> int:
	return -1 if menu.highlight == null else Rr2Assets.MAIN_MENU_SIGNS.find(menu.highlight.sheet.key)

func _test_tour_and_idle(runner: Node) -> void:
	var harness = _menu(runner)
	var menu = _screen(harness)
	var stage = harness.module.stage
	runner.assert_true(harness.base_script() == MAIN_MENU_SCREEN and stage.background_key == Rr2Assets.MAIN_MENU_BACKGROUND and stage.palette_key == Rr2Assets.MAIN_MENU_PALETTE and stage.actor_step_milliseconds == Rr2Assets.MAIN_MENU_STEP_MILLISECONDS, "the menu shows its scene with a 125 ms actor step")
	runner.assert_true(menu.actors().size() == 2 and menu.rabbit.base_position == Rr2Assets.MAIN_MENU_RABBIT_POSITION and menu.mouse.sheet.key == Rr2Assets.MAIN_MENU_CONTROL_PANEL_MOUSE and not harness.module.menu_tour_heard, "the menu starts with the Rabbit and the card Mouse and nothing else")
	for ii in Rr2Assets.MAIN_MENU_TOUR_SPEECH.size():
		var line = Rr2Assets.MAIN_MENU_TOUR_SPEECH[ii]
		var waited = 0
		if ii == 0:
			harness.step()
		else:
			_finish_line(harness)
			waited = _ticks_until_playing(harness, line)
		var shown = [_playing(harness), menu.rabbit.track_index, menu.mouse.sheet.key, menu.mouse.track_index, _highlight_index(menu), waited]
		runner.assert_true(shown == [line, TOUR_RABBIT_TRACKS[ii], Rr2Assets.MAIN_MENU_MOUSE, TOUR_MOUSE_TRACKS[ii], TOUR_SIGNS[ii], TOUR_PAUSE_TICKS[ii]], "tour row " + str(ii) + " shows its line, tracks, highlight, and pause " + str(shown))
	runner.assert_true(harness.module.menu_tour_heard, "the tour counts as heard")
	_finish_line(harness)
	runner.assert_true(menu.rabbit.track_index == 0 and menu.mouse.sheet.key == Rr2Assets.MAIN_MENU_MOUSE and menu.mouse.track_index == 0 and _playing(harness) == "", "the tour ends quietly on track 0")
	harness.step(IDLE_WAIT_TICKS - 1)
	var quiet_before_wait_ends = _playing(harness) == ""
	harness.step()
	runner.assert_true(quiet_before_wait_ends and _playing(harness) == Rr2Assets.MAIN_MENU_IDLE_SOUNDS[0] and menu.mouse.sheet.key == Rr2Assets.MAIN_MENU_CONTROL_PANEL_MOUSE, "ambience and the card Mouse start 50 ticks after the idle wait")
	_finish_line(harness)
	var second = _playing(harness)
	_finish_line(harness)
	runner.assert_true([second, _playing(harness)] == [Rr2Assets.MAIN_MENU_IDLE_SOUNDS[1], Rr2Assets.MAIN_MENU_IDLE_SOUNDS[0]], "the two ambience effects alternate")
	harness.click(RABBIT_POINT)
	harness.step()
	runner.assert_true(_playing(harness) == Rr2Assets.MAIN_MENU_TOUR_SPEECH[0], "the Rabbit replays the tour from idle")
	for ii in 3:
		_finish_line(harness)
		_ticks_until_playing(harness, Rr2Assets.MAIN_MENU_TOUR_SPEECH[ii + 1])
	var lit = _highlight_index(menu)
	harness.click(RABBIT_POINT)
	var cleared = _highlight_index(menu)
	harness.step()
	runner.assert_true(lit == 0 and cleared == -1 and _playing(harness) == Rr2Assets.MAIN_MENU_TOUR_SPEECH[0], "a Rabbit click mid-line restarts the tour and removes the highlight")
	harness.stop()

func _test_return_entries(runner: Node) -> void:
	var harness = _menu(runner, true, true)
	var menu = _screen(harness)
	runner.assert_true(_playing(harness) == Rr2Assets.MAIN_MENU_GREETING_SPEECH and menu.rabbit.track_index == Rr2MainMenuRules.GREETING_RABBIT_TRACK, "a returning visit greets with 627 and track 5")
	var greeting_ticks = harness.step_until(func(): return menu.rabbit.track_index == 0, TICK_LIMIT)
	runner.assert_true(greeting_ticks >= GREETING_TICK_RANGE.x and greeting_ticks <= GREETING_TICK_RANGE.y and _playing(harness) == "", "the greeting ends when the Rabbit holds " + str(greeting_ticks))
	harness.module.show_sign_in()
	harness.step()
	runner.assert_true(harness.module.menu_visited, "leaving the menu marks it visited")
	harness.press(KEY_Z)
	harness.step(2)
	runner.assert_true(harness.base_script() == SIGN_IN_SCREEN and not harness.module.menu_visited, "typing a new name clears the visited flag")
	harness.module.show_main_menu()
	harness.step()
	var silent = _playing(harness) == ""
	harness.step(IDLE_WAIT_TICKS - 1)
	silent = silent and _playing(harness) == ""
	harness.step()
	runner.assert_true(silent and _playing(harness) == Rr2Assets.MAIN_MENU_IDLE_SOUNDS[0], "a visit after a new name is silent until the idle wait ends")
	harness.stop()

func _test_activities(runner: Node) -> void:
	var harness = _menu(runner, true)
	for ii in Rr2Session.ACTIVITIES.size() * 2:
		var activity_index = ii % Rr2Session.ACTIVITIES.size()
		var uses_key = ii >= Rr2Session.ACTIVITIES.size()
		var activity = Rr2Session.ACTIVITIES[activity_index]
		var label = activity + (" key" if uses_key else " sign")
		harness.module.show_main_menu()
		harness.step()
		if uses_key:
			harness.press(SIGN_KEYS[activity_index])
		else:
			harness.click(SIGN_POINTS[activity_index])
		harness.step()
		var ride = _screen(harness)
		var naming = harness.base_script() == TRAIN_RIDE_SCREEN and _playing(harness) == Rr2Assets.MAIN_MENU_SIGN_CLICK_SPEECH and ride.actors().is_empty() and ride.cover != null
		_finish_line(harness)
		naming = naming and _playing(harness) == Rr2Assets.MAIN_MENU_ACTIVITY_SPEECH[activity_index] and not ride.riding
		runner.assert_true(naming, label + " names the activity over a blank screen")
		_finish_line(harness)
		runner.assert_true(ride.riding and ride.cover == null and harness.module.stage.background_key == Rr2Assets.TRAIN_RIDE_BACKGROUND and ride.actors().size() == 13 and ride.destination.track_index == activity_index and _playing(harness) == Rr2Assets.TRAIN_RIDE_SOUND, label + " shows the ride with its destination")
		var destination = ACTIVITY_SCREENS.get(activity, PLACEHOLDER_SCREEN)
		var ride_ticks = harness.step_until(func(): return harness.base_script() == destination, TICK_LIMIT)
		runner.assert_true(ride_ticks >= RIDE_TICK_RANGE.x and ride_ticks <= RIDE_TICK_RANGE.y and (destination != PLACEHOLDER_SCREEN or _screen(harness).activity == activity) and _playing(harness) == ACTIVITY_TITLE_SOUNDS.get(activity, ""), label + " enters its activity when the ride ends " + str(ride_ticks))
	harness.module.show_main_menu()
	harness.step()
	harness.click(SHARED_EDGE_POINT)
	harness.step()
	runner.assert_true(harness.base_script() == TRAIN_RIDE_SCREEN and _screen(harness).activity == Rr2Session.ACTIVITIES[3], "the Dance sign wins where it overlaps the Rabbit")
	harness.stop()
	harness = _menu(runner, true, false, false)
	harness.click(SIGN_POINTS[0])
	harness.step()
	runner.assert_true(harness.base_script() == TRAIN_RIDE_SCREEN and _screen(harness).riding and _playing(harness) == Rr2Assets.TRAIN_RIDE_SOUND, "with speech off the ride starts at once")
	harness.stop()

func _test_cancel_and_skip(runner: Node) -> void:
	var harness = _menu(runner, true)
	harness.click(SIGN_POINTS[1])
	harness.press(KEY_1)
	harness.click(SIGN_POINTS[2])
	harness.step()
	runner.assert_true(_screen(harness).activity == Rr2Session.ACTIVITIES[1], "input after a choice does not change it")
	var ride = _screen(harness)
	harness.click(SIGN_POINTS[0])
	harness.press(KEY_3)
	harness.step()
	runner.assert_true(_screen(harness) == ride and not ride.riding and _playing(harness) == Rr2Assets.MAIN_MENU_SIGN_CLICK_SPEECH, "clicks and digits during the naming lines change nothing")
	harness.press(KEY_ESCAPE)
	harness.step()
	runner.assert_true(harness.base_script() == MAIN_MENU_SCREEN and harness.module.flow.overlays().is_empty() and _playing(harness) == Rr2Assets.MAIN_MENU_GREETING_SPEECH, "Escape during naming returns to the menu without a dialog")
	harness.press(KEY_2)
	harness.step()
	_finish_line(harness)
	_finish_line(harness)
	ride = _screen(harness)
	harness.press(KEY_4)
	harness.step()
	runner.assert_true(_screen(harness) == ride and ride.riding and ride.activity == Rr2Session.ACTIVITIES[1], "digits during the ride are ignored")
	harness.press(KEY_ESCAPE)
	harness.step()
	runner.assert_true(harness.base_script() == MAIN_MENU_SCREEN and harness.module.flow.overlays().is_empty(), "Escape during the ride returns to the menu without a dialog")
	harness.press(KEY_3)
	harness.step()
	_finish_line(harness)
	_finish_line(harness)
	harness.click(EMPTY_POINT)
	harness.step()
	runner.assert_true(harness.base_script() == MATCH_INTRO_SCREEN, "a click during the ride enters the activity on the next tick")
	harness.stop()

func _test_control_panel_and_help(runner: Node) -> void:
	var harness = _menu(runner)
	var menu = _screen(harness)
	harness.step()
	for ii in 3:
		_finish_line(harness)
		_ticks_until_playing(harness, Rr2Assets.MAIN_MENU_TOUR_SPEECH[ii + 1])
	harness.click(MOUSE_POINT)
	var panel_open = harness.module.flow.overlays().size() == 1 and _playing(harness) == "" and menu.highlight == null and menu.rabbit.track_index == 0 and menu.mouse.sheet.key == Rr2Assets.MAIN_MENU_CONTROL_PANEL_MOUSE
	harness.step(IDLE_WAIT_TICKS)
	runner.assert_true(panel_open and _playing(harness) == "", "the Mouse opens the Control Panel and cancels the tour")
	harness.press(KEY_ESCAPE)
	harness.step(2)
	runner.assert_true(harness.module.flow.overlays().is_empty() and _screen(harness) == menu and _playing(harness) == Rr2Assets.MAIN_MENU_IDLE_SOUNDS[0], "ambience resumes at once after the panel closes")
	menu.play_help()
	harness.step()
	for ii in Rr2Assets.MAIN_MENU_HELP_SPEECH.size():
		var shown = [_playing(harness), menu.mouse.sheet.key, menu.mouse.track_index]
		runner.assert_true(shown == [Rr2Assets.MAIN_MENU_HELP_SPEECH[ii], Rr2Assets.MAIN_MENU_MOUSE, HELP_MOUSE_TRACKS[ii]], "help line " + str(ii) + " uses its Mouse track " + str(shown))
		_finish_line(harness)
	runner.assert_true(menu.mouse.sheet.key == Rr2Assets.MAIN_MENU_CONTROL_PANEL_MOUSE and _playing(harness) == "", "help ends on the card Mouse")
	harness.step(IDLE_WAIT_TICKS)
	runner.assert_true(_playing(harness) in Rr2Assets.MAIN_MENU_IDLE_SOUNDS, "the idle wait follows help")
	harness.stop()

func _test_quit_and_dead_keys(runner: Node) -> void:
	var harness = _menu(runner)
	var menu = _screen(harness)
	harness.step()
	for keycode in [KEY_ENTER, KEY_SPACE, KEY_F1]:
		harness.press(keycode)
	harness.step()
	runner.assert_true(_screen(harness) == menu and harness.module.flow.overlays().is_empty() and _playing(harness) == Rr2Assets.MAIN_MENU_TOUR_SPEECH[0], "Enter, Space, and F1 change nothing")
	harness.press(KEY_ESCAPE)
	runner.assert_true(harness.top_script() == QUIT_DIALOG and _playing(harness) == Rr2Assets.QUIT_QUESTION_SPEECH, "Escape during the tour opens the quit dialog")
	_finish_line(harness)
	harness.step(10)
	runner.assert_true(_playing(harness) == "", "the tour waits under the dialog")
	harness.click(QUIT_NO_POINT)
	_finish_line(harness)
	harness.step(2)
	runner.assert_true(harness.module.flow.overlays().is_empty() and _playing(harness) == Rr2Assets.MAIN_MENU_TOUR_SPEECH[1], "NO resumes the tour with its next line")
	harness.module.menu_tour_heard = true
	harness.module.show_main_menu()
	harness.step()
	harness.step_until(func(): return _playing(harness) in Rr2Assets.MAIN_MENU_IDLE_SOUNDS, TICK_LIMIT)
	harness.press(KEY_ESCAPE)
	runner.assert_true(harness.top_script() == QUIT_DIALOG, "Escape while idle opens the quit dialog")
	harness.click(QUIT_YES_POINT)
	_finish_line(harness)
	harness.step(2)
	runner.assert_true(harness.exit_count == 1, "YES leaves the game")
	harness.stop()
