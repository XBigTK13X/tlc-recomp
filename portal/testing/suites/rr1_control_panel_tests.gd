extends RefCounted

const Rr1TestSupport = preload("res://testing/suites/rr1_test_support.gd")
const ErrorCounter = preload("res://testing/suites/error_counter.gd")
const OUTSIDE_POINT = Vector2(10, 380)
const EARS_POINT = Vector2(440, 20)
const BODY_POINT = Vector2(100, 200)
const FIRST_BLINK_TICKS = 50
const HUB_PAGE = [Rr1Assets.PANEL_HELP_BUTTON, Rr1Assets.PANEL_EDUCATION_BUTTON, Rr1Assets.PANEL_LEVELS_BUTTON, Rr1Assets.PANEL_SIGN_IN_BUTTON, Rr1Assets.PANEL_SPEECH_BUTTON, Rr1Assets.PANEL_SOUND_BUTTON, Rr1Assets.PANEL_EXIT_BUTTON]
const ACTIVITIES = ["match", "label", "sort", "train"]

func run(runner: Node) -> void:
	if Rr1TestSupport.EngineTestSupport.retail_pack() == null:
		return
	var counter = ErrorCounter.new()
	OS.add_logger(counter)
	_test_first_open_and_layout(runner)
	_test_activity_pages(runner)
	_test_toggles(runner)
	_test_word_group(runner)
	_test_levels(runner)
	_test_education(runner)
	_test_help(runner)
	_test_navigation_and_close(runner)
	_test_dialogs(runner)
	OS.remove_logger(counter)
	var errors = counter.messages.filter(func(message): return not message.begins_with("FAIL: "))
	runner.assert_true(errors.is_empty(), "the Control Panel logs no errors " + str(errors))

func _start(runner: Node, save_name: String, opened_before: bool = true):
	var harness = Rr1TestSupport.start(runner, save_name, [Rr1TestSupport.PANEL_TEST_PROFILE])
	var session: Rr1Session = harness.module.session
	session.set_active_profile(Rr1TestSupport.PANEL_TEST_PROFILE)
	session.control_panel_opened_before = opened_before
	harness.module.session.hub_greeted = true
	harness.goto_station_hub()
	harness.step()
	return harness

func _open_from_hub(runner: Node, save_name: String, opened_before: bool = true):
	var harness = _start(runner, save_name, opened_before)
	harness.click(Rr1TestSupport.HUB_MAT_POINT)
	harness.wait_panel_idle()
	return harness

func _open_in_activity(runner: Node, save_name: String, activity: String):
	var harness = _start(runner, save_name)
	harness.goto_activity(activity)
	harness.module.open_control_panel(activity)
	harness.wait_panel_idle()
	return harness

func _press(harness, sheet_key: String) -> bool:
	harness.step()
	harness.click_panel_button(sheet_key)
	return harness.wait_panel_idle()

func _press_and_leave(harness, sheet_key: String) -> void:
	harness.step()
	harness.click_panel_button(sheet_key)
	harness.step_until(func(): return harness.panel() == null, Rr1TestSupport.PANEL_IDLE_TICK_LIMIT)
	harness.step()

func _reloaded(harness) -> Rr1Session:
	return Rr1Session.load_from(harness.host.save_directory)

func _page_keys(harness) -> Array:
	return harness.panel().current_page().buttons.map(func(button): return button.sheet_key)

func _track(harness, sheet_key: String) -> int:
	var button = harness.panel_button(sheet_key)
	return button.actor.track_index if button != null and button.actor != null else -1

func _test_first_open_and_layout(runner: Node) -> void:
	var harness = _start(runner, "panel_first_open", false)
	harness.finishes_sounds = false
	harness.click(Rr1TestSupport.HUB_MAT_POINT)
	var panel = harness.panel()
	runner.assert_true(panel != null and harness.host.sound.current_key() == Rr1Assets.PANEL_FIRST_OPEN_LINE and not panel.is_idle(), "the first open plays 22046 and waits for it")
	harness.click(OUTSIDE_POINT)
	harness.step(2)
	runner.assert_true(harness.panel() == panel, "clicks are ignored during the first-open line")
	harness.host.sound.notify_playback_finished()
	harness.step()
	runner.assert_true(panel.is_idle() and _reloaded(harness).control_panel_opened_before, "the panel becomes idle after the line and the first open is persisted")
	runner.assert_true(panel.frame.base_position == Rr1Assets.PANEL_FRAME_POSITION and panel.frame.layer == TlcScreenFlow.OVERLAY_LAYER_STRIDE + panel.FRAME_LAYER and panel.eyes.base_position == Rr1Assets.PANEL_MAT_EYES_POSITION and not panel.eyes.is_active(), "the frame sits at (58,3) above the screen and the eyes wait for their first blink")
	runner.assert_true(_page_keys(harness) == HUB_PAGE, "the hub page has HELP, EDUCATION, LEVELS, SIGN-IN, SPEECH, SOUND, EXIT " + str(_page_keys(harness)))
	runner.assert_true(harness.module.stage.palette_key == Rr1Assets.HUB_PALETTE, "the panel keeps the palette of the screen below")
	harness.stop()
	harness = _start(runner, "panel_second_open", true)
	harness.finishes_sounds = false
	harness.click(Rr1TestSupport.HUB_MAT_POINT)
	panel = harness.panel()
	runner.assert_true(panel != null and panel.is_idle() and harness.host.sound.current_key() != Rr1Assets.PANEL_FIRST_OPEN_LINE, "later opens skip the first-open line")
	harness.step(FIRST_BLINK_TICKS - 1)
	runner.assert_true(not panel.eyes.is_active(), "no blink before 5 s")
	harness.step()
	runner.assert_true(panel.eyes.is_active(), "Mat blinks 5 s after the panel opens")
	harness.stop()

func _test_activity_pages(runner: Node) -> void:
	for activity in ACTIVITIES:
		var harness = _open_in_activity(runner, "panel_" + activity, activity)
		var keys = _page_keys(harness)
		var expected_speed = activity == "sort"
		runner.assert_true(keys.has(Rr1Assets.PANEL_MAIN_MENU_BUTTON) and not keys.has(Rr1Assets.PANEL_SIGN_IN_BUTTON) and keys.has(Rr1Assets.PANEL_SORT_SPEED_BUTTON) == expected_speed, activity + " page has MAIN MENU, no SIGN-IN, and the speed button only in Sort " + str(keys))
		_press_and_leave(harness, Rr1Assets.PANEL_MAIN_MENU_BUTTON)
		runner.assert_true(harness.base_script() == Rr1TestSupport.STATION_HUB_SCREEN, "MAIN MENU in " + activity + " returns to the hub")
		harness.stop()

func _test_word_group(runner: Node) -> void:
	for activity in ["match", "label"]:
		var harness = _start(runner, "panel_group_" + activity)
		if activity == "match":
			harness.module.show_match_play(Rr1Words.NO_GROUP)
		else:
			harness.module.show_label_play(true)
		harness.step()
		harness.step_until(func(): return harness.base().is_accepting(), Rr1TestSupport.PANEL_IDLE_TICK_LIMIT)
		var screen = harness.base()
		var first_group: int = screen.dealt_group
		var next_group: int = (first_group + 1) % harness.module.words().group_count()
		harness.module.open_control_panel(activity)
		harness.wait_panel_idle()
		harness.sounds.clear()
		_press(harness, Rr1Assets.PANEL_WORD_GROUP_BUTTON)
		runner.assert_true(harness.sounds.has(Rr1Assets.PANEL_WORD_GROUP_NAMES[first_group]) and _track(harness, Rr1Assets.PANEL_WORD_GROUP_BUTTON) == next_group, activity + " word group button says the shown group and moves to the next")
		harness.click(OUTSIDE_POINT)
		harness.step_until(func(): return harness.panel() == null and screen.dealt_group == next_group and screen.is_accepting(), Rr1TestSupport.PANEL_IDLE_TICK_LIMIT)
		var records: Array = screen.rules.cards.map(func(card): return card.record) if activity == "match" else screen.rules.records
		var group_records: Array = harness.module.words().group(next_group)
		var strays = records.filter(func(record): return not group_records.has(record))
		runner.assert_true(screen.dealt_group == next_group and not records.is_empty() and strays.is_empty(), activity + " deals the next round from the chosen group only")
		harness.stop()

func _test_toggles(runner: Node) -> void:
	var harness = _open_from_hub(runner, "panel_toggles")
	var sound = harness.host.sound
	harness.sounds.clear()
	_press(harness, Rr1Assets.PANEL_SPEECH_BUTTON)
	runner.assert_true(harness.sounds.has(Rr1Assets.PANEL_SPEECH_OFF_LINE) and sound.is_category_muted(TlcSoundChannel.Category.SPEECH) and not _reloaded(harness).speech_enabled, "SPEECH off says 22039, mutes speech, and is persisted")
	runner.assert_true(_track(harness, Rr1Assets.PANEL_SPEECH_BUTTON) == Rr1Assets.PanelToggleTrack.OFF and _track(harness, Rr1Assets.PANEL_HELP_BUTTON) == Rr1Assets.PanelToggleTrack.OFF, "SPEECH and HELP show their off track")
	harness.sounds.clear()
	_press(harness, Rr1Assets.PANEL_SPEECH_BUTTON)
	runner.assert_true(harness.sounds.has(Rr1Assets.PANEL_SPEECH_ON_LINE) and not sound.is_category_muted(TlcSoundChannel.Category.SPEECH) and _reloaded(harness).speech_enabled and _track(harness, Rr1Assets.PANEL_SPEECH_BUTTON) == Rr1Assets.PanelToggleTrack.ON, "SPEECH on unmutes speech and says 22040")
	harness.sounds.clear()
	_press(harness, Rr1Assets.PANEL_SOUND_BUTTON)
	runner.assert_true(harness.sounds.has(Rr1Assets.PANEL_SOUND_OFF_LINE) and sound.is_category_muted(TlcSoundChannel.Category.EFFECT) and not _reloaded(harness).sound_enabled and _track(harness, Rr1Assets.PANEL_SOUND_BUTTON) == Rr1Assets.PanelToggleTrack.OFF, "SOUND off says 22037, mutes effects, and is persisted")
	harness.sounds.clear()
	_press(harness, Rr1Assets.PANEL_SOUND_BUTTON)
	runner.assert_true(harness.sounds.has(Rr1Assets.PANEL_SOUND_ON_LINE) and not sound.is_category_muted(TlcSoundChannel.Category.EFFECT) and _reloaded(harness).sound_enabled, "SOUND on unmutes effects and says 22038")
	harness.stop()
	harness = _open_in_activity(runner, "panel_speed", "sort")
	harness.sounds.clear()
	_press(harness, Rr1Assets.PANEL_SORT_SPEED_BUTTON)
	runner.assert_true(harness.sounds.has(Rr1Assets.PANEL_SORT_SPEED_NAMES[0]) and _reloaded(harness).sort_speed == 1 and _track(harness, Rr1Assets.PANEL_SORT_SPEED_BUTTON) == 1, "the speed button says the current speed, advances to the next, and is persisted")
	for ii in 3:
		_press(harness, Rr1Assets.PANEL_SORT_SPEED_BUTTON)
	runner.assert_true(_reloaded(harness).is_sort_speed_off() and _track(harness, Rr1Assets.PANEL_SORT_SPEED_BUTTON) == Rr1Assets.PanelSortSpeedTrack.OFF, "the speed cycles back to off after four presses")
	harness.stop()

func _test_levels(runner: Node) -> void:
	var harness = _open_from_hub(runner, "panel_levels")
	var profile = Rr1TestSupport.PANEL_TEST_PROFILE
	_press(harness, Rr1Assets.PANEL_LEVELS_BUTTON)
	var rows = Rr1Assets.PANEL_MATCH_LEVEL_ROWS
	runner.assert_true(harness.panel_button(rows[5]) != null and _track(harness, rows[0]) == Rr1Assets.PanelLevelRowTrack.CURRENT and _track(harness, rows[5]) == Rr1Assets.PanelLevelRowTrack.OTHER, "LEVELS on the hub opens the Match page with 6 rows and level 1 current")
	runner.assert_true(_track(harness, Rr1Assets.PANEL_BACK_A_PAGE_BUTTON) == Rr1Assets.PanelPageButtonTrack.DISABLED and _track(harness, Rr1Assets.PANEL_NEXT_PAGE_BUTTON) == Rr1Assets.PanelPageButtonTrack.ENABLED, "BACK is greyed on the first levels page")
	harness.sounds.clear()
	_press(harness, rows[5])
	runner.assert_true(harness.sounds.has(Rr1Assets.PANEL_MATCH_LEVEL_NAMES[5]) and _track(harness, rows[5]) == Rr1Assets.PanelLevelRowTrack.CURRENT and _track(harness, rows[0]) == Rr1Assets.PanelLevelRowTrack.OTHER, "a level row says its name and takes the badge")
	_press(harness, Rr1Assets.PANEL_DONE_BUTTON)
	runner.assert_true(_page_keys(harness) == HUB_PAGE and _reloaded(harness).level(profile, "match") == 6, "DONE returns to the main page and Match level 6 is saved")
	_press(harness, Rr1Assets.PANEL_LEVELS_BUTTON)
	_press(harness, Rr1Assets.PANEL_NEXT_PAGE_BUTTON)
	runner.assert_true(harness.panel_button(Rr1Assets.PANEL_SORT_LEVEL_ROWS[0]) != null, "NEXT moves to the Sort levels page")
	_press(harness, Rr1Assets.PANEL_NEXT_PAGE_BUTTON)
	runner.assert_true(harness.panel_button(Rr1Assets.PANEL_LABEL_LEVEL_ROWS[0]) != null, "NEXT moves to the Label levels page")
	_press(harness, Rr1Assets.PANEL_LABEL_LEVEL_ROWS[3])
	_press(harness, Rr1Assets.PANEL_NEXT_PAGE_BUTTON)
	runner.assert_true(harness.panel_button(Rr1Assets.PANEL_TRAIN_LEVEL_ROWS[0]) != null and _track(harness, Rr1Assets.PANEL_NEXT_PAGE_BUTTON) == Rr1Assets.PanelPageButtonTrack.DISABLED and _reloaded(harness).level(profile, "label") == 4, "leaving the Label page saves level 4; NEXT is greyed on Train")
	_press(harness, Rr1Assets.PANEL_BACK_A_PAGE_BUTTON)
	runner.assert_true(harness.panel_button(Rr1Assets.PANEL_LABEL_LEVEL_ROWS[3]) != null and _track(harness, Rr1Assets.PANEL_LABEL_LEVEL_ROWS[3]) == Rr1Assets.PanelLevelRowTrack.CURRENT, "BACK returns to Label with level 4 current")
	_press(harness, Rr1Assets.PANEL_DONE_BUTTON)
	harness.stop()
	harness = _open_in_activity(runner, "panel_levels_activity", "train")
	_press(harness, Rr1Assets.PANEL_LEVELS_BUTTON)
	runner.assert_true(harness.panel_button(Rr1Assets.PANEL_TRAIN_LEVEL_ROWS[0]) != null, "LEVELS inside an activity opens that activity's page")
	runner.assert_true(harness.panel_button(Rr1Assets.PANEL_BACK_A_PAGE_BUTTON) == null and harness.panel_button(Rr1Assets.PANEL_NEXT_PAGE_BUTTON) == null, "the levels page inside an activity has no BACK or NEXT")
	harness.stop()

func _test_education(runner: Node) -> void:
	var harness = _open_from_hub(runner, "panel_education")
	_press(harness, Rr1Assets.PANEL_EDUCATION_BUTTON)
	var page = harness.panel().current_page()
	runner.assert_true(page.actors.size() == 1 and page.actors[0].sheet.key == Rr1Assets.PANEL_EDUCATION_INTRO_PAGE and _page_keys(harness) == Rr1Assets.PANEL_EDUCATION_TABS + [Rr1Assets.PANEL_DONE_BUTTON], "EDUCATION shows the intro page, three topics, and DONE")
	var sheets: Array = Rr1Assets.PANEL_EDUCATION_PAGES[2]
	_press(harness, Rr1Assets.PANEL_EDUCATION_TABS[2])
	runner.assert_true(harness.panel().current_page().actors[0].sheet.key == sheets[0] and _track(harness, Rr1Assets.PANEL_BACK_A_PAGE_BUTTON) == Rr1Assets.PanelPageButtonTrack.DISABLED, "a topic opens on its first page with BACK greyed")
	for ii in sheets.size():
		_press(harness, Rr1Assets.PANEL_NEXT_PAGE_BUTTON)
	runner.assert_true(harness.panel().current_page().actors[0].sheet.key == sheets.back() and _track(harness, Rr1Assets.PANEL_NEXT_PAGE_BUTTON) == Rr1Assets.PanelPageButtonTrack.DISABLED, "NEXT stops on the last page and is greyed there")
	_press(harness, Rr1Assets.PANEL_BACK_A_PAGE_BUTTON)
	runner.assert_true(harness.panel().current_page().actors[0].sheet.key == sheets[sheets.size() - 2], "BACK flips one page back")
	_press(harness, Rr1Assets.PANEL_DONE_BUTTON)
	runner.assert_true(_page_keys(harness) == Rr1Assets.PANEL_EDUCATION_TABS + [Rr1Assets.PANEL_DONE_BUTTON], "DONE in a topic returns to the topics page")
	_press(harness, Rr1Assets.PANEL_DONE_BUTTON)
	runner.assert_true(_page_keys(harness) == HUB_PAGE, "DONE on the topics page returns to the main page")
	harness.stop()

func _test_help(runner: Node) -> void:
	var harness = _open_from_hub(runner, "panel_help")
	_press(harness, Rr1Assets.PANEL_SPEECH_BUTTON)
	harness.step()
	harness.click_panel_button(Rr1Assets.PANEL_HELP_BUTTON)
	harness.step_until(func(): return harness.top_script() == Rr1TestSupport.MESSAGE_DIALOG, Rr1TestSupport.PANEL_IDLE_TICK_LIMIT)
	var dialog = harness.top()
	runner.assert_true(dialog != null and harness.top_script() == Rr1TestSupport.MESSAGE_DIALOG and dialog.message_key == Rr1Assets.DIALOG_HELP_NEEDS_SPEECH and not dialog.has_cancel, "HELP with speech off shows the OK dialog")
	harness.click(Vector2(Rr1Assets.DIALOG_OK_HOTSPOT.get_center()))
	harness.wait_panel_idle()
	runner.assert_true(harness.panel() != null and harness.panel().is_idle(), "OK returns to the idle panel")
	_press(harness, Rr1Assets.PANEL_SPEECH_BUTTON)
	harness.sounds.clear()
	_press_and_leave(harness, Rr1Assets.PANEL_HELP_BUTTON)
	harness.step(2)
	runner.assert_true(harness.panel() == null and harness.sounds.has(Rr1Assets.HUB_HELP_LINE), "HELP with speech on closes the panel and the Rabbit gives help " + str(harness.sounds))
	harness.stop()

func _test_navigation_and_close(runner: Node) -> void:
	var harness = _open_from_hub(runner, "panel_sign_in")
	_press_and_leave(harness, Rr1Assets.PANEL_SIGN_IN_BUTTON)
	runner.assert_true(harness.base_script() == Rr1TestSupport.SIGN_IN_SCREEN, "SIGN-IN returns to the Sign-In screen")
	harness.stop()
	for point in [OUTSIDE_POINT, EARS_POINT]:
		harness = _open_from_hub(runner, "panel_close")
		harness.step()
		harness.click(BODY_POINT)
		harness.step()
		runner.assert_true(harness.panel() != null, "clicks on the panel body do nothing")
		harness.click(point)
		harness.step()
		runner.assert_true(harness.panel() == null and harness.base_script() == Rr1TestSupport.STATION_HUB_SCREEN, "a click at " + str(point) + " closes the panel")
		harness.stop()
	harness = _open_from_hub(runner, "panel_exit")
	_press_and_leave(harness, Rr1Assets.PANEL_EXIT_BUTTON)
	runner.assert_true(harness.top_script() == Rr1TestSupport.QUIT_DIALOG and not harness.base().rabbit.frozen, "EXIT closes the panel and opens the quit dialog, which does not freeze the hub")
	harness.click(Vector2(Rr1Assets.QUIT_NO_HOTSPOT.get_center()))
	harness.step()
	runner.assert_true(harness.top_script() == Rr1TestSupport.STATION_HUB_SCREEN and harness.exit_count == 0, "NO closes the quit dialog")
	harness.press(KEY_ESCAPE)
	harness.sounds.clear()
	harness.click(Vector2(Rr1Assets.QUIT_YES_HOTSPOT.get_center()))
	harness.step(3)
	runner.assert_true(harness.exit_count == 1 and harness.sounds.has(Rr1Assets.QUIT_GOODBYE), "YES says goodbye and leaves the game")
	harness.stop()

func _test_dialogs(runner: Node) -> void:
	for accepted in [false, true]:
		var harness = _start(runner, "panel_dialogs")
		var answers: Array = []
		harness.module.open_message_dialog(Rr1Assets.DIALOG_DELETE_NAME, true, func(answer): answers.append(answer))
		var dialog = harness.top()
		runner.assert_true(dialog.box.base_position == Rr1Assets.DIALOG_BOX_POSITION and dialog.message.base_position == Rr1Assets.DIALOG_MESSAGE_POSITION, "the Cancel/OK dialog box is at (100,110) and its message at (120,130)")
		var hotspot = Rr1Assets.DIALOG_OK_HOTSPOT if accepted else Rr1Assets.DIALOG_CANCEL_HOTSPOT
		harness.click(Vector2(hotspot.get_center()))
		harness.step()
		runner.assert_true(answers == [accepted] and harness.top_script() == Rr1TestSupport.STATION_HUB_SCREEN, "the dialog answers " + str(accepted) + " and closes")
		harness.stop()
