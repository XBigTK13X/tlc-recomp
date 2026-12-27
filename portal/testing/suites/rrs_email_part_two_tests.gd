extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const EmailTests = preload("res://testing/suites/rrs_email_tests.gd")

const SAVE_DIRECTORY = "user://test_rrs_email_part_two/"
const STEP = EmailTests.STEP_MILLISECONDS
const ROW = RrsLips.ROW_MILLISECONDS
const HEAR_LIMIT = 2000
const PRINT_WAIT = 400
const IDLE = RrsEmailTalker.IDLE_MILLISECONDS
const LEFT = RrsEmailLetter.LEFT
const RIGHT = RrsEmailLetter.RIGHT
const FULL = RrsEmailLetter.BLANK_COUNT
const ARRIVE = RrsAssets.EMAIL_HELPER_ARRIVES
const LEAVE = RrsAssets.EMAIL_HELPER_LEAVES
const TALK = RrsAssets.EMAIL_HELPER_TALKS

static func run(runner: Node) -> void:
	if not FileAccess.file_exists(EmailTests.PACK_PATH):
		print("SKIP: no retail pack at " + EmailTests.PACK_PATH)
		return
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var harness = EmailTests.Harness.new()
	harness.attach(runner, "rrs", ShellTestSupport.SharedPacks.open_path(EmailTests.PACK_PATH), SAVE_DIRECTORY, RrsAssets.NATIVE_SIZE)
	harness.module = RrsModule.new()
	harness.start_module()
	_test_first_lists(runner, harness)
	_test_mouth(runner, harness)
	_test_cuts(runner, harness)
	_test_wrong_lines(runner, harness)
	_test_reminder_on_full(runner, harness)
	_test_send(runner, harness)
	_test_leave_reminder(runner, harness)
	_test_help_and_idle(runner, harness)
	_test_music(runner, harness)
	_test_print(runner, harness)
	_test_touch(runner, harness)
	_test_overlay_cut(runner, harness)
	harness.stop()
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)

static func _sounds(steps: Array) -> Array:
	return steps.filter(func(entry): return entry.has("sound")).map(func(entry): return str(entry.sound))

static func _table(harness: EmailTests.Harness, field: String) -> Variant:
	return harness.screen().table[field]

static func _figure(harness: EmailTests.Harness) -> int:
	var actor = harness.screen().talker.figure.current
	return 0 if actor == null else int(actor.sheet.key.get_slice(":", 1))

static func _hear(harness: EmailTests.Harness) -> Dictionary:
	var talker = harness.screen().talker
	var clips: Array = []
	var figures: Array = []
	var last_key = ""
	for ii in HEAR_LIMIT:
		harness.run_milliseconds(STEP)
		var shown = _figure(harness)
		if shown != 0 and (figures.is_empty() or figures.back() != shown):
			figures.append(shown)
		var key: String = talker.line_queue.current_key
		if key != "" and key != last_key:
			clips.append(key)
		last_key = key
		if key != "":
			harness.finish_voices()
		if not talker.is_listing() and not talker.figure.is_present():
			break
	return {"clips": clips, "figures": figures}

static func _quiet(harness: EmailTests.Harness, activity: int = 3) -> RrsEmailScreen:
	harness.enter_room(activity)
	_hear(harness)
	harness.module.sound_handles.clear()
	return harness.screen()

static func _run_until(harness: EmailTests.Harness, condition: Callable) -> bool:
	for ii in HEAR_LIMIT:
		if condition.call():
			return true
		harness.run_milliseconds(STEP)
	return condition.call()

static func _helper_point(harness: EmailTests.Harness) -> Vector2i:
	return harness.screen().board.composition.region(RrsAssets.EMAIL_HELPER_REGION).get_center()

static func _test_first_lists(runner: Node, harness: EmailTests.Harness) -> void:
	for level in EmailTests.ACTIVITIES.size():
		harness.enter_room(EmailTests.ACTIVITIES[level])
		var expected = _sounds(_table(harness, RrsAssets.EMAIL_FIELD_INTRODUCTIONS)[level])
		var heard = _hear(harness)
		runner.assert_eq(heard.clips, expected, "level %d says its introduction" % level)
		runner.assert_eq(heard.figures, [ARRIVE, RrsAssets.EMAIL_HELPER_GESTURES["gesture_greet"], TALK, RrsAssets.EMAIL_HELPER_GESTURES["gesture_offer"], LEAVE], "level %d moves the helper through the introduction" % level)
		var requested = ["arrive", "gesture_greet", "leave"].map(func(cue): return RrsAssets.EMAIL_CUE_SOUNDS[cue]) + [RrsAssets.EMAIL_OFFER_SOUND]
		runner.assert_true(requested.all(func(key): return harness.module.sound_handles.has(key)), "level %d plays the movement sounds" % level)
		harness.finish()
		harness.open_letter()
		heard = _hear(harness)
		runner.assert_eq(heard.clips, _sounds(_table(harness, RrsAssets.EMAIL_FIELD_RETURN_LINES)[level]), "level %d says its return list with nothing filled" % level)
		runner.assert_eq(heard.figures, [], "the return list has no figure")
	harness.enter_room(3)
	harness.run_milliseconds(STEP * 2)
	var talker = harness.screen().talker
	runner.assert_eq([_figure(harness), talker.line_queue.current_key], [ARRIVE, ""], "the list waits for the arrival")

static func _test_mouth(runner: Node, harness: EmailTests.Harness) -> void:
	harness.enter_room(3)
	var talker = harness.screen().talker
	runner.assert_true(_run_until(harness, func(): return talker.line_queue.current_key != ""), "the helper talks")
	var mouths = harness.module.lips(talker.line_queue.current_key)
	var actor = talker.figure.talk_actor
	var shown: Array = []
	for ii in mouths.size():
		harness.run_milliseconds(ROW)
		shown.append(actor.event_index)
	runner.assert_eq(shown, mouths.map(func(mouth): return int(mouth) + 1), "the mouth shows one row each 125 ms")
	harness.run_milliseconds(ROW)
	runner.assert_eq(actor.event_index, RrsEmailTalker.TALK_REST, "and rests")

static func _test_cuts(runner: Node, harness: EmailTests.Harness) -> void:
	harness.enter_room(3)
	var screen = harness.screen()
	var talker = screen.talker
	_run_until(harness, func(): return talker.line_queue.current_key != "")
	harness.module.sound_handles.erase(RrsAssets.EMAIL_CUE_SOUNDS["leave"])
	harness.tap(harness.tray_point(LEFT))
	runner.assert_true(screen.piece.is_held() and talker.line_queue.current_key == "" and not talker.is_listing(), "a press cuts the talk and still acts")
	runner.assert_eq(_figure(harness), LEAVE, "the helper goes")
	runner.assert_true(not harness.module.sound_handles.has(RrsAssets.EMAIL_CUE_SOUNDS["leave"]), "without its sound")
	harness.tap(EmailTests.BESIDE_LETTER)
	harness.run_milliseconds(625)
	harness.tap(_helper_point(harness))
	harness.run_milliseconds(STEP)
	runner.assert_eq([_figure(harness), talker.line_queue.is_running()], [LEAVE, false], "the next list waits for the departure")
	runner.assert_true(_run_until(harness, func(): return _figure(harness) == ARRIVE), "then it starts")

static func _test_wrong_lines(runner: Node, harness: EmailTests.Harness) -> void:
	for level in EmailTests.ACTIVITIES.size():
		for side: String in RrsEmailLetter.SIDES:
			var screen = _quiet(harness, EmailTests.ACTIVITIES[level])
			var other = RIGHT if side == LEFT else LEFT
			harness.carry(side, harness.blank_of(other))
			var expected = str(_table(harness, RrsAssets.EMAIL_FIELD_WRONG_LINES)[level][side])
			var heard = _hear(harness)
			runner.assert_eq([heard.clips, heard.figures, screen.letter.mistakes], [[expected], [], 1], "wrong %s tile at level %d" % [side, level])

static func _test_reminder_on_full(runner: Node, harness: EmailTests.Harness) -> void:
	var screen = _quiet(harness)
	var reminder = _sounds(_table(harness, RrsAssets.EMAIL_FIELD_REMINDER))
	harness.fill(FULL - 1)
	harness.carry(screen.letter.side_of(FULL - 1), FULL - 1)
	harness.run_milliseconds(STEP * 4)
	runner.assert_eq(screen.talker.line_queue.current_key, "", "the reminder waits for the placed sound")
	harness.finish_voices()
	runner.assert_eq(_hear(harness).clips, reminder, "the sixth word brings the reminder")
	harness.carry(screen.letter.side_of(0), 0)
	harness.finish_voices()
	runner.assert_eq(_hear(harness).clips, reminder, "so does a later word in a full letter")

static func _send_and_hear(harness: EmailTests.Harness) -> Dictionary:
	harness.tap(harness.button_point(RrsEmailBoard.SEND))
	harness.finish_voices()
	return _hear(harness)

static func _fill_accepted(harness: EmailTests.Harness) -> void:
	var screen = harness.screen()
	var accepted: Array = screen.table[RrsAssets.EMAIL_FIELD_LEVELS][screen.level][RrsAssets.EMAIL_FIELD_ACCEPTED]
	for ii in FULL:
		screen.letter.place(ii, screen.letter.side_of(ii), int(accepted[ii][0]))
		screen.board.refresh_blank(ii)

static func _test_send(runner: Node, harness: EmailTests.Harness) -> void:
	var screen = _quiet(harness)
	var incomplete: Array = _table(harness, RrsAssets.EMAIL_FIELD_INCOMPLETE_LINES)
	var verdicts: Array = _table(harness, RrsAssets.EMAIL_FIELD_VERDICTS)
	harness.fill(FULL - 1)
	var heard = _send_and_hear(harness)
	runner.assert_true(heard.clips.size() == 1 and incomplete.has(heard.clips[0]) and heard.figures.is_empty(), "five words bring an incomplete line")
	harness.control(KEY_S)
	harness.press(KEY_A)
	runner.assert_eq(_hear(harness).clips, [], "a cut Send of five words says nothing")
	_fill_accepted(harness)
	heard = _send_and_hear(harness)
	runner.assert_eq(heard.clips, _sounds(verdicts[1]), "a sensible letter")
	runner.assert_eq(heard.figures, [ARRIVE, RrsAssets.EMAIL_HELPER_GESTURES["gesture_read"], RrsAssets.EMAIL_HELPER_GESTURES["gesture_cheer"], TALK, LEAVE], "the helper reads and cheers")
	var accepted: Array = screen.table[RrsAssets.EMAIL_FIELD_LEVELS][screen.level][RrsAssets.EMAIL_FIELD_ACCEPTED]
	var tray: Dictionary = screen.table[RrsAssets.EMAIL_FIELD_LEVELS][screen.level][RrsAssets.EMAIL_FIELD_TRAYS][RrsEmailLetter.SIDES.find(screen.letter.side_of(0))]
	for offset in 6:
		var event = int(tray[RrsAssets.EMAIL_FIELD_FIRST_EVENT]) + offset
		if not accepted[0].any(func(value): return int(value) == event):
			screen.letter.place(0, screen.letter.side_of(0), event)
			break
	harness.control(KEY_S)
	harness.press(KEY_A)
	runner.assert_eq(_hear(harness).clips, _sounds(verdicts[0]), "an odd letter, also when the Send sound is cut")
	runner.assert_eq(_send_and_hear(harness).clips, _sounds(verdicts[0]), "Send can be repeated")
	runner.assert_true(screen.state == RrsEmailScreen.State.WORKING and not screen.piece.is_flying() and harness.screen() == screen, "Send neither locks nor leaves")

static func _test_leave_reminder(runner: Node, harness: EmailTests.Harness) -> void:
	var screen = _quiet(harness)
	harness.fill(FULL)
	harness.tap(harness.button_point(RrsEmailBoard.LEAVE))
	runner.assert_eq(screen.state, RrsEmailScreen.State.WORKING, "a full unsent letter stays")
	runner.assert_eq(_hear(harness).clips, _sounds(_table(harness, RrsAssets.EMAIL_FIELD_REMINDER)), "with the reminder")
	harness.control(KEY_D)
	runner.assert_eq(screen.state, RrsEmailScreen.State.LEAVING, "the second Leave leaves")
	screen = _quiet(harness)
	harness.fill(FULL)
	_send_and_hear(harness)
	harness.control(KEY_D)
	runner.assert_eq(screen.state, RrsEmailScreen.State.LEAVING, "after Send it leaves at once")

static func _test_help_and_idle(runner: Node, harness: EmailTests.Harness) -> void:
	var screen = _quiet(harness)
	var help: Array = _table(harness, RrsAssets.EMAIL_FIELD_HELP_LINES)[0]
	var idle: Array = _table(harness, RrsAssets.EMAIL_FIELD_IDLE_LINES)[0]
	var helper: Array = _table(harness, RrsAssets.EMAIL_FIELD_HELPER_LINES)[0]
	harness.press(KEY_F1)
	runner.assert_eq(_hear(harness).clips, _sounds(help[0]), "Help starts the shared counter")
	harness.run_milliseconds(IDLE - STEP * 4)
	runner.assert_true(not screen.talker.is_listing(), "quiet before 60 s")
	harness.run_milliseconds(STEP * 4)
	runner.assert_eq(_hear(harness).clips, _sounds(idle[1]), "idle takes the next number")
	harness.tap(_helper_point(harness))
	runner.assert_eq(_hear(harness).clips, _sounds(helper[2]), "so does the helper")
	harness.tap(harness.button_point(RrsEmailBoard.HELP))
	runner.assert_eq(_hear(harness).clips, _sounds(help[3]), "and the Help button")
	for input in ["key", "press"]:
		harness.run_milliseconds(IDLE - 1000)
		if input == "key":
			harness.press(KEY_A)
		else:
			harness.tap(EmailTests.BESIDE_LETTER)
		harness.run_milliseconds(IDLE - 1000)
		runner.assert_true(not screen.talker.is_listing(), "a %s restarts the idle time" % input)
		harness.run_milliseconds(1000 + STEP)
		runner.assert_true(screen.talker.is_listing(), "idle returns after a %s" % input)
		_hear(harness)
	harness.control(KEY_P)
	harness.step(2)
	harness.run_milliseconds(IDLE + 1000)
	runner.assert_true(not screen.talker.is_listing(), "no idle list under the options board")
	harness.module.close_overlay()
	harness.step(2)
	harness.fill(FULL)
	harness.press(KEY_F1)
	runner.assert_eq(_hear(harness).clips, _sounds(_table(harness, RrsAssets.EMAIL_FIELD_REMINDER)), "with six words Help is the reminder")

static func _test_music(runner: Node, harness: EmailTests.Harness) -> void:
	harness.enter_room(3)
	var screen = harness.screen()
	var player = harness.host.music_player
	harness.run_milliseconds(STEP)
	runner.assert_true(not screen.talker.music_started, "no music during the first list")
	_hear(harness)
	runner.assert_eq([player.current_key(), player.is_looping(), player.is_paused()], [screen.talker.music_key, true, false], "the music loops after it")
	harness.module.session.music_enabled = false
	harness.enter_room(3)
	_hear(harness)
	runner.assert_true(player.is_paused(), "music is off with the setting")
	harness.module.session.music_enabled = true
	harness.finish()
	runner.assert_eq(player.current_key(), "", "the music is gone in the room")

static func _wait_for_print(harness: EmailTests.Harness) -> void:
	harness.run_milliseconds(PRINT_WAIT)
	harness.step(2)

static func _test_print(runner: Node, harness: EmailTests.Harness) -> void:
	for by_key in [false, true]:
		var screen = _quiet(harness)
		harness.fill(2)
		var blanks = screen.letter.blanks.duplicate()
		if by_key:
			harness.control(KEY_T)
		else:
			harness.tap(harness.button_point(RrsEmailBoard.PRINT))
		runner.assert_true(harness.module.flow.overlays().is_empty(), "Print waits for its button")
		_wait_for_print(harness)
		var overlay = harness.module.flow.top_screen() as RrsJournalPrint
		runner.assert_true(overlay != null, "Print opens the preview")
		if overlay == null:
			return
		runner.assert_eq(overlay.page.get_size(), RrsAssets.NATIVE_SIZE, "the page is the whole stage")
		harness.press(KEY_ESCAPE)
		harness.step(2)
		runner.assert_true(harness.module.flow.overlays().is_empty() and harness.screen() == screen and screen.letter.blanks == blanks, "Cancel returns to the letter")
	_quiet(harness)
	harness.control(KEY_T)
	_wait_for_print(harness)
	var saving = harness.module.flow.top_screen() as RrsJournalPrint
	harness.press(KEY_ENTER)
	var directory = saving.job.saved_directory
	runner.assert_true(saving.job.saved and FileAccess.file_exists(directory.path_join(RrsAssets.EMAIL_PRINT_IMAGE_FILE)), "Save writes the page")
	runner.assert_true(not FileAccess.file_exists(directory.path_join(RrsAssets.JOURNAL_PRINT_TEXT_FILE)), "and no text file")
	harness.press(KEY_ENTER)
	harness.step(2)
	var leaving = _quiet(harness)
	harness.control(KEY_T)
	harness.control(KEY_D)
	_wait_for_print(harness)
	runner.assert_true(harness.module.flow.overlays().is_empty() and leaving.state == RrsEmailScreen.State.LEAVING, "Leave drops a Print that has not opened")

static func _test_touch(runner: Node, harness: EmailTests.Harness) -> void:
	var screen = _quiet(harness)
	harness.carry(LEFT, harness.blank_of(LEFT))
	harness.button(harness.tray_point(RIGHT))
	harness.button(harness.aim(harness.blank_of(RIGHT)), false)
	runner.assert_eq(screen.letter.filled_count(), 2, "tap and tap, or drag")
	_hear(harness)
	harness.tap(_helper_point(harness))
	runner.assert_true(screen.talker.is_listing(), "a tap on the helper speaks")

static func _test_overlay_cut(runner: Node, harness: EmailTests.Harness) -> void:
	var screen = _quiet(harness)
	harness.press(KEY_F1)
	harness.run_milliseconds(STEP)
	harness.module.handle_back()
	harness.step(2)
	runner.assert_true(not screen.talker.is_listing() and screen.talker.line_queue.current_key == "", "an overlay cuts the list")
	harness.module.close_overlay()
	harness.step(2)
	harness.run_milliseconds(IDLE + STEP)
	runner.assert_true(screen.talker.is_listing(), "the idle time runs on")
