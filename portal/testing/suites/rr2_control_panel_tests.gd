extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const ErrorCounter = preload("res://testing/suites/error_counter.gd")
const PACK_PATH = "res://retail/rr2.tlczip"
const SAVE_DIRECTORY = "user://test_rr2_control_panel/"
const PANEL_SCRIPT = "res://game/rr2/overlay/rr2_control_panel.gd"
const MESSAGE_DIALOG = "res://game/rr2/overlay/rr2_message_dialog.gd"
const QUIT_DIALOG = "res://game/rr2/overlay/rr2_quit_dialog.gd"
const MAIN_MENU_SCREEN = "res://game/rr2/screen/rr2_main_menu_screen.gd"
const SIGN_IN_SCREEN = "res://game/rr2/screen/sign_in_screen.gd"
const PROFILE_NAME = "Amy"
const MOUSE_POINT = Vector2(60, 270)
const OUTSIDE_POINT = Vector2(10, 10)
const EYES_POINT = Vector2(440, 20)
const BLOCKER_POINTS = [Vector2(100, 200), Vector2(60, 100), Vector2(420, 300)]
const OK_POINT = Vector2(350, 230)
const CANCEL_POINT = Vector2(270, 230)
const QUIT_YES_POINT = Vector2(150, 190)
const QUIT_NO_POINT = Vector2(320, 190)
const FIRST_BLINK_TICKS = 50
const TICK_LIMIT = 200
const PLACEHOLDER_ACTIVITIES = ["vowel_pond", "match", "dance"]

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: Rr2Module
	var cancel_answers: Array = []

	func _module() -> TlcShellModule:
		return module

	func panel():
		for overlay in module.flow.overlays():
			if overlay.get_script().resource_path == PANEL_SCRIPT:
				return overlay
		return null

	func wait_idle() -> bool:
		return step_until(func(): return panel() != null and panel().is_idle() and module.flow.top_screen() == panel(), TICK_LIMIT) >= 0

	func button(sheet_key: String):
		return panel().current_page().button_with_sheet(sheet_key)

	func click_button(sheet_key: String) -> void:
		var found = button(sheet_key)
		var spot_name = panel().BUTTON_SPOT_PREFIX + str(panel().current_page().buttons.find(found))
		click(Vector2(panel().hotspots.spot_rect(spot_name).get_center()))

	func press_button(sheet_key: String) -> bool:
		step()
		click_button(sheet_key)
		return wait_idle()

	func press_and_leave(sheet_key: String) -> void:
		step()
		click_button(sheet_key)
		step_until(func(): return panel() == null, TICK_LIMIT)
		step(2)

	func session() -> Rr2Session:
		return module.session

	func reloaded() -> Rr2Session:
		return Rr2Session.load_from(SAVE_DIRECTORY)

func run(runner: Node) -> void:
	_test_book_rules(runner)
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	var counter = ErrorCounter.new()
	OS.add_logger(counter)
	_test_first_open(runner)
	_test_main_pages(runner)
	_test_close_spots_and_freeze(runner)
	_test_toggles(runner)
	_test_help(runner)
	_test_education(runner)
	_test_levels(runner)
	_test_level_cancel(runner)
	_test_scores(runner)
	_test_navigation(runner)
	_test_dialogs(runner)
	await runner.get_tree().process_frame
	OS.remove_logger(counter)
	var errors = counter.messages.filter(func(message): return not message.begins_with("FAIL: "))
	runner.assert_true(errors.is_empty(), "the RR2 Control Panel logs no errors " + str(errors))

func _test_book_rules(runner: Node) -> void:
	var hub = Rr2PanelBook.HUB_CONTEXT
	var hub_buttons = Rr2PanelBook.main_page_buttons(hub)
	var activity_buttons = Rr2PanelBook.main_page_buttons("match")
	runner.assert_true(hub_buttons.has(Rr2Assets.PANEL_SIGN_IN_BUTTON) and not hub_buttons.has(Rr2Assets.PANEL_MAIN_MENU_BUTTON) and activity_buttons.has(Rr2Assets.PANEL_MAIN_MENU_BUTTON) and not activity_buttons.has(Rr2Assets.PANEL_SIGN_IN_BUTTON), "only the hub signs in and only activities return to the menu")
	runner.assert_true(Rr2PanelBook.page_count(hub) == 4 and Rr2PanelBook.page_count("dance") == 1 and Rr2PanelBook.levels_open_mode(hub) == Rr2PanelBook.OpenMode.PUSH and Rr2PanelBook.levels_open_mode("dance") == Rr2PanelBook.OpenMode.REPLACE, "the hub books have four pages and activity books one")
	runner.assert_true([Rr2PanelBook.score_row(2, 3), Rr2PanelBook.score_row(0, 0), Rr2PanelBook.score_row(5, 5)] == ["66 %", "", "100 %"], "the percentage truncates and is empty without tries")

func _start(runner: Node, context: String = Rr2PanelBook.HUB_CONTEXT, opened_before: bool = true) -> Harness:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var session = Rr2Session.load_from(SAVE_DIRECTORY)
	session.create_profile(PROFILE_NAME)
	if opened_before:
		session.mark_control_panel_opened(PROFILE_NAME)
	session.save()
	var harness = Harness.new()
	harness.attach(runner, "rr2", TlcPack.open_path(PACK_PATH), SAVE_DIRECTORY)
	harness.module = Rr2Module.new()
	harness.start_module()
	harness.module.sign_in(PROFILE_NAME)
	harness.module.menu_tour_heard = true
	if context == Rr2PanelBook.HUB_CONTEXT:
		harness.module.show_main_menu()
	else:
		harness.module.show_activity(context)
	harness.step(2)
	return harness

func _open(runner: Node, context: String = Rr2PanelBook.HUB_CONTEXT) -> Harness:
	var harness = _start(runner, context)
	_reopen(harness, context)
	return harness

func _reopen(harness: Harness, context: String) -> void:
	if context == Rr2PanelBook.HUB_CONTEXT:
		harness.click(MOUSE_POINT)
	else:
		harness.module.open_control_panel(context)
	harness.wait_idle()

func _contexts() -> Array:
	return [Rr2PanelBook.HUB_CONTEXT] + Rr2Session.ACTIVITIES

func _test_first_open(runner: Node) -> void:
	var harness = _start(runner, Rr2PanelBook.HUB_CONTEXT, false)
	harness.finishes_sounds = false
	harness.click(MOUSE_POINT)
	var heard: Array = []
	var locked = true
	for ii in Rr2Assets.PANEL_FIRST_OPEN_SPEECH.size():
		harness.step_until(func(): return harness.host.sound.is_playing(), TICK_LIMIT)
		heard.append(harness.host.sound.current_key())
		harness.click(OUTSIDE_POINT)
		harness.press(KEY_ESCAPE)
		harness.step()
		locked = locked and harness.panel() != null and not harness.panel().is_idle()
		harness.host.sound.notify_playback_finished()
	runner.assert_true(heard == Rr2Assets.PANEL_FIRST_OPEN_SPEECH and locked and harness.wait_idle(), "a new player hears the four lines in order with input locked " + str(heard))
	runner.assert_true(harness.reloaded().control_panel_opened_before(PROFILE_NAME), "the first-open flag survives a reload")
	harness.press(KEY_ESCAPE)
	harness.step(2)
	harness.click(MOUSE_POINT)
	harness.step(2)
	runner.assert_true(harness.panel() != null and harness.panel().is_idle() and not harness.host.sound.is_playing(), "the second open is silent and idle")
	harness.stop()

func _test_main_pages(runner: Node) -> void:
	for context in _contexts():
		var harness = _open(runner, context)
		var panel = harness.panel()
		var score_x = 296 if context == Rr2PanelBook.HUB_CONTEXT else 322
		var placed = true
		for ii in panel.current_page().buttons.size():
			var button = panel.current_page().buttons[ii]
			var spot: Rect2i = panel.hotspots.spot_rect(panel.BUTTON_SPOT_PREFIX + str(ii))
			placed = placed and button.actor.base_position == button.position and spot == Rect2i(button.position, button.actor.sheet.cel_size(0))
		var keys = panel.current_page().buttons.map(func(button): return button.sheet_key)
		runner.assert_true(keys == Rr2PanelBook.main_page_buttons(context) and placed and harness.button(Rr2Assets.PANEL_SCORE_BUTTON).position.x == score_x, context + " shows its main page with hotspots on the buttons")
		runner.assert_true(panel.frame.base_position == Rr2Assets.PANEL_FRAME_POSITION and panel.eyes.state == TlcActor.ActorState.STOPPED, context + " shows the frame without eyes")
		harness.step(FIRST_BLINK_TICKS)
		runner.assert_true(panel.eyes.state != TlcActor.ActorState.STOPPED, context + " blinks after five seconds")
		harness.press(KEY_ESCAPE)
		harness.step(2)
		runner.assert_true(harness.panel() == null, context + " closes with Escape")
		harness.stop()

func _test_close_spots_and_freeze(runner: Node) -> void:
	var harness = _start(runner)
	var menu = harness.module.flow.base_screen()
	_reopen(harness, Rr2PanelBook.HUB_CONTEXT)
	var frozen = menu.actors().all(func(actor): return actor.frozen)
	for point in BLOCKER_POINTS:
		harness.click(point)
	harness.step(2)
	runner.assert_true(frozen and harness.panel() != null, "the menu is frozen and the blocker rectangles do nothing")
	harness.click(OUTSIDE_POINT)
	harness.step(2)
	runner.assert_true(harness.panel() == null and menu.actors().all(func(actor): return not actor.frozen), "an outside click closes and the menu resumes")
	_reopen(harness, Rr2PanelBook.HUB_CONTEXT)
	harness.click(EYES_POINT)
	harness.step(2)
	runner.assert_true(harness.panel() == null, "the eyes close the panel")
	harness.stop()

func _test_toggles(runner: Node) -> void:
	var harness = _open(runner)
	harness.sounds.clear()
	harness.press_button(Rr2Assets.PANEL_SPEECH_BUTTON)
	var off = Rr2Assets.PanelToggleTrack.OFF
	var on = Rr2Assets.PanelToggleTrack.ON
	runner.assert_true(harness.sounds.has(Rr2Assets.PANEL_SPEECH_OFF_SPEECH) and harness.button(Rr2Assets.PANEL_SPEECH_BUTTON).actor.track_index == off and harness.button(Rr2Assets.PANEL_HELP_BUTTON).actor.track_index == off, "speech off speaks and shows track 1 on speech and help")
	runner.assert_true(harness.host.sound.is_category_muted(TlcSoundChannel.Category.SPEECH) and not harness.reloaded().speech_enabled(PROFILE_NAME), "speech off is muted and saved")
	harness.press(KEY_ESCAPE)
	harness.step(2)
	_reopen(harness, Rr2PanelBook.HUB_CONTEXT)
	runner.assert_true(harness.button(Rr2Assets.PANEL_SPEECH_BUTTON).track == off and harness.button(Rr2Assets.PANEL_HELP_BUTTON).track == off, "speech off is kept by Escape and shown on reopening")
	harness.sounds.clear()
	harness.press_button(Rr2Assets.PANEL_SPEECH_BUTTON)
	runner.assert_true(harness.sounds.has(Rr2Assets.PANEL_SPEECH_ON_SPEECH) and harness.button(Rr2Assets.PANEL_SPEECH_BUTTON).actor.track_index == on and harness.button(Rr2Assets.PANEL_HELP_BUTTON).actor.track_index == on and harness.reloaded().speech_enabled(PROFILE_NAME), "speech on speaks, shows track 0, and is saved")
	harness.sounds.clear()
	harness.press_button(Rr2Assets.PANEL_SOUND_BUTTON)
	runner.assert_true(harness.sounds.has(Rr2Assets.PANEL_SOUND_OFF_SPEECH) and harness.button(Rr2Assets.PANEL_SOUND_BUTTON).actor.track_index == off and harness.host.sound.is_category_muted(TlcSoundChannel.Category.EFFECT) and not harness.reloaded().sound_enabled(PROFILE_NAME), "sound off mutes effects, shows track 1, and is saved")
	harness.sounds.clear()
	harness.press_button(Rr2Assets.PANEL_SOUND_BUTTON)
	runner.assert_true(harness.sounds.has(Rr2Assets.PANEL_SOUND_ON_SPEECH) and harness.button(Rr2Assets.PANEL_SOUND_BUTTON).actor.track_index == on and harness.reloaded().sound_enabled(PROFILE_NAME), "sound on speaks, shows track 0, and is saved")
	harness.stop()

func _test_help(runner: Node) -> void:
	var harness = _open(runner)
	harness.press_button(Rr2Assets.PANEL_SPEECH_BUTTON)
	harness.step()
	harness.click_button(Rr2Assets.PANEL_HELP_BUTTON)
	harness.step_until(func(): return harness.top_script() == MESSAGE_DIALOG, TICK_LIMIT)
	var dialog = harness.module.flow.top_screen()
	runner.assert_true(harness.top_script() == MESSAGE_DIALOG and dialog.message_key == Rr2Assets.DIALOG_HELP_NEEDS_SPEECH_MESSAGE and not dialog.has_cancel, "help without speech shows the message")
	harness.click(OUTSIDE_POINT)
	harness.press(KEY_ESCAPE)
	harness.press(KEY_ENTER)
	harness.step(2)
	runner.assert_true(harness.top_script() == MESSAGE_DIALOG, "the help message has only its OK spot")
	harness.click(OK_POINT)
	runner.assert_true(harness.wait_idle(), "OK returns to the idle page")
	harness.press_button(Rr2Assets.PANEL_SPEECH_BUTTON)
	harness.press_and_leave(Rr2Assets.PANEL_HELP_BUTTON)
	harness.step()
	runner.assert_true(harness.panel() == null and harness.sounds.has(Rr2Assets.MAIN_MENU_HELP_SPEECH[0]), "help with speech closes the panel and starts the menu help")
	harness.stop()
	for activity in PLACEHOLDER_ACTIVITIES:
		var activity_harness = _open(runner, activity)
		activity_harness.press_and_leave(Rr2Assets.PANEL_HELP_BUTTON)
		runner.assert_true(activity_harness.panel() == null and activity_harness.module.flow.base_screen().help_request_count == 1, activity + " is asked for its help")
		activity_harness.stop()

func _test_education(runner: Node) -> void:
	var harness = _open(runner)
	harness.press_button(Rr2Assets.PANEL_EDUCATION_BUTTON)
	for ii in Rr2Assets.PANEL_EDUCATION_TOPIC_BUTTONS.size():
		var sheets: Array = Rr2Assets.PANEL_EDUCATION_TOPIC_PAGES[ii]
		harness.press_button(Rr2Assets.PANEL_EDUCATION_TOPIC_BUTTONS[ii])
		var first = _page_sheet(harness) == sheets[0] and harness.button(Rr2Assets.PANEL_BACK_PAGE_BUTTON).track == Rr2Assets.PanelPageButtonTrack.DISABLED
		harness.press_button(Rr2Assets.PANEL_BACK_PAGE_BUTTON)
		first = first and _page_sheet(harness) == sheets[0]
		for jj in sheets.size():
			harness.press_button(Rr2Assets.PANEL_NEXT_PAGE_BUTTON)
		var last = _page_sheet(harness) == sheets.back() and harness.button(Rr2Assets.PANEL_NEXT_PAGE_BUTTON).track == Rr2Assets.PanelPageButtonTrack.DISABLED
		harness.press_button(Rr2Assets.PANEL_DONE_BUTTON)
		runner.assert_true(first and last and harness.panel().pages.size() == 2, "topic " + str(ii + 1) + " pages from first to last and DONE returns to the topics")
	harness.press_button(Rr2Assets.PANEL_DONE_BUTTON)
	runner.assert_true(harness.panel().pages.size() == 1, "DONE on the topics returns to the main page")
	harness.stop()

func _page_sheet(harness: Harness) -> String:
	return harness.panel().current_page().actors[0].sheet.key

func _row_tracks(harness: Harness, activity_index: int) -> Array:
	return Rr2Assets.PANEL_LEVEL_ROWS[activity_index].map(func(sheet_key): return harness.button(sheet_key).actor.track_index)

func _test_levels(runner: Node) -> void:
	var harness = _open(runner)
	harness.press_button(Rr2Assets.PANEL_LEVELS_BUTTON)
	for ii in Rr2Session.ACTIVITIES.size():
		var back_track = harness.button(Rr2Assets.PANEL_BACK_PAGE_BUTTON).track
		var next_track = harness.button(Rr2Assets.PANEL_NEXT_PAGE_BUTTON).track
		var ends = back_track == (1 if ii == 0 else 0) and next_track == (1 if ii == Rr2Session.ACTIVITIES.size() - 1 else 0)
		var activity = Rr2Session.ACTIVITIES[ii]
		harness.press_button(Rr2Assets.PANEL_LEVEL_ROWS[ii][Rr2Session.MAX_LEVEL])
		var deferred = harness.session().level(PROFILE_NAME, activity) == Rr2Session.MIN_LEVEL
		runner.assert_true(_page_sheet(harness) == Rr2Assets.PANEL_LEVEL_CAPTIONS[ii] and ends and deferred and _row_tracks(harness, ii) == [0, 0, 0, 1], activity + " highlights row 4 without storing it yet")
		if ii < Rr2Session.ACTIVITIES.size() - 1:
			harness.press_button(Rr2Assets.PANEL_NEXT_PAGE_BUTTON)
		else:
			harness.press_button(Rr2Assets.PANEL_DONE_BUTTON)
		runner.assert_true(harness.reloaded().level(PROFILE_NAME, activity) == Rr2Session.MAX_LEVEL, activity + " is stored on leaving its page")
	runner.assert_true(harness.panel().pages.size() == 1, "DONE on the hub levels returns to the main page")
	harness.stop()
	for ii in Rr2Session.ACTIVITIES.size():
		var activity = Rr2Session.ACTIVITIES[ii]
		if not PLACEHOLDER_ACTIVITIES.has(activity):
			continue
		var activity_harness = _open(runner, activity)
		var screen = activity_harness.module.flow.base_screen()
		activity_harness.press_button(Rr2Assets.PANEL_LEVELS_BUTTON)
		var single = activity_harness.panel().pages.size() == 1 and activity_harness.button(Rr2Assets.PANEL_NEXT_PAGE_BUTTON) == null
		activity_harness.press_and_leave(Rr2Assets.PANEL_DONE_BUTTON)
		runner.assert_true(single and activity_harness.panel() == null and screen.level_restart_count == 0, activity + " shows one levels page and an unchanged level does not restart")
		_reopen(activity_harness, activity)
		activity_harness.press_button(Rr2Assets.PANEL_LEVELS_BUTTON)
		activity_harness.press_button(Rr2Assets.PANEL_LEVEL_ROWS[ii][Rr2Session.MAX_LEVEL])
		activity_harness.press_and_leave(Rr2Assets.PANEL_DONE_BUTTON)
		runner.assert_true(activity_harness.reloaded().level(PROFILE_NAME, activity) == Rr2Session.MAX_LEVEL and screen.level_restart_count == 1, activity + " stores level 4 and restarts")
		activity_harness.stop()

func _test_level_cancel(runner: Node) -> void:
	var harness = _open(runner)
	harness.press_button(Rr2Assets.PANEL_LEVELS_BUTTON)
	harness.press_button(Rr2Assets.PANEL_LEVEL_ROWS[0][2])
	harness.press_button(Rr2Assets.PANEL_NEXT_PAGE_BUTTON)
	harness.press_button(Rr2Assets.PANEL_LEVEL_ROWS[1][2])
	harness.press(KEY_ESCAPE)
	harness.step(2)
	var reloaded = harness.reloaded()
	runner.assert_true(harness.panel() == null and reloaded.level(PROFILE_NAME, "word_mine") == 0 and reloaded.level(PROFILE_NAME, "vowel_pond") == 0, "Escape restores the levels from before the panel opened")
	harness.stop()

func _label_texts(harness: Harness) -> Array:
	return _labels(harness).map(func(label): return label.text)

func _labels(harness: Harness) -> Array:
	return harness.module.stage.text_layer.get_children()

func _test_scores(runner: Node) -> void:
	var harness = _open(runner)
	harness.session().set_score(PROFILE_NAME, "word_mine", 0, 2, 3)
	harness.session().set_score(PROFILE_NAME, "match", 1, 7, 0)
	harness.press_button(Rr2Assets.PANEL_SCORE_BUTTON)
	var labels = _labels(harness)
	runner.assert_true(_label_texts(harness).slice(0, 8) == ["1", "2", "3", "66 %", "2", "0", "0", ""], "the first rows show level, correct, tries, and percentage " + str(_label_texts(harness)))
	var anchors = labels.slice(0, 4).map(func(label): return label.anchor_point)
	var expected = [Vector2i(118, 123), Vector2i(208 - labels[1].measure("2"), 123), Vector2i(288 - labels[2].measure("3"), 123), Vector2i(400 - labels[3].measure("66 %"), 123)]
	runner.assert_true(anchors == expected and labels[4].anchor_point.y == 153, "the numbers sit on the spec columns")
	for ii in Rr2Session.ACTIVITIES.size():
		runner.assert_true(_page_sheet(harness) == Rr2Assets.PANEL_SCORE_HEADERS[ii], "score page " + str(ii + 1) + " shows its header")
		if ii == Rr2Assets.Activity.MATCH:
			runner.assert_true(_label_texts(harness) == ["1", "0", "2", "7", "3", "0", "4", "0"] and _labels(harness)[3].anchor_point.x == 278 - _labels(harness)[3].measure("7"), "Match shows one count per level")
		if ii < Rr2Session.ACTIVITIES.size() - 1:
			harness.press_button(Rr2Assets.PANEL_NEXT_PAGE_BUTTON)
	harness.press_button(Rr2Assets.PANEL_DONE_BUTTON)
	runner.assert_true(harness.panel().pages.size() == 1 and _labels(harness).is_empty(), "DONE removes the numbers and returns to the main page")
	harness.stop()
	for ii in Rr2Session.ACTIVITIES.size():
		var activity = Rr2Session.ACTIVITIES[ii]
		var activity_harness = _open(runner, activity)
		var screen_labels = _labels(activity_harness).size()
		activity_harness.press_button(Rr2Assets.PANEL_SCORE_BUTTON)
		var buttons = activity_harness.panel().current_page().buttons.map(func(button): return button.sheet_key)
		runner.assert_true(buttons == [Rr2Assets.PANEL_DONE_BUTTON] and _page_sheet(activity_harness) == Rr2Assets.PANEL_SCORE_HEADERS[ii], activity + " has its score page with DONE only")
		activity_harness.press(KEY_ESCAPE)
		activity_harness.step(2)
		runner.assert_true(_labels(activity_harness).size() == screen_labels, activity + " leaves no numbers behind")
		activity_harness.stop()

func _test_navigation(runner: Node) -> void:
	var harness = _open(runner)
	harness.press_and_leave(Rr2Assets.PANEL_SIGN_IN_BUTTON)
	runner.assert_true(harness.base_script() == SIGN_IN_SCREEN and harness.module.flow.overlays().is_empty() and harness.sounds.has(Rr2Assets.PANEL_SIGN_IN_SPEECH), "SIGN-IN goes to Sign-In")
	harness.stop()
	for activity in Rr2Session.ACTIVITIES:
		var activity_harness = _open(runner, activity)
		activity_harness.press_and_leave(Rr2Assets.PANEL_MAIN_MENU_BUTTON)
		runner.assert_true(activity_harness.base_script() == MAIN_MENU_SCREEN and activity_harness.module.flow.overlays().is_empty() and activity_harness.sounds.has(Rr2Assets.PANEL_MAIN_MENU_SPEECH), activity + " returns to the main menu")
		activity_harness.stop()

func _test_dialogs(runner: Node) -> void:
	for context in _contexts():
		var harness = _open(runner, context)
		harness.press_and_leave(Rr2Assets.PANEL_EXIT_BUTTON)
		runner.assert_true(harness.panel() == null and harness.top_script() == QUIT_DIALOG, context + " EXIT closes the panel and asks")
		harness.sounds.clear()
		harness.click(QUIT_NO_POINT)
		harness.step(3)
		runner.assert_true(harness.module.flow.overlays().is_empty() and harness.sounds.has(Rr2Assets.QUIT_DECLINED_SPEECH) and harness.exit_count == 0, context + " NO returns to the screen")
		_reopen(harness, context)
		harness.press_and_leave(Rr2Assets.PANEL_EXIT_BUTTON)
		harness.click(QUIT_YES_POINT)
		harness.step(3)
		runner.assert_true(harness.exit_count == 1 and harness.sounds.has(Rr2Assets.QUIT_GOODBYE_SPEECH), context + " YES leaves the game")
		harness.stop()
	var dialog_harness = _start(runner)
	for point in [OK_POINT, CANCEL_POINT]:
		dialog_harness.sounds.clear()
		dialog_harness.module.open_message_dialog(Rr2Assets.DIALOG_DELETE_NAME_MESSAGE, true, func(accepted): dialog_harness.cancel_answers.append(accepted))
		dialog_harness.step()
		dialog_harness.click(point)
		dialog_harness.step(3)
	runner.assert_true(dialog_harness.cancel_answers == [true, false] and dialog_harness.sounds.has(Rr2Assets.DIALOG_CANCEL_SPEECH) and dialog_harness.module.flow.overlays().is_empty(), "OK and Cancel answer and close the dialog")
	dialog_harness.cancel_answers.clear()
	dialog_harness.stop()
