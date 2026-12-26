extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const JournalTests = preload("res://testing/suites/rrs_journal_tests.gd")

const SAVE_DIRECTORY = "user://test_rrs_journal_part_two/"
const CLIP_LIMIT = 10
const STEP = JournalTests.STEP_MILLISECONDS
const PRINT_WAIT = 400
const REGION_WAIT = 1200
const FIRST_REGION_SPOT = Vector2(60, 180)
const SECOND_REGION_SPOT = Vector2(200, 60)
const FIRST_OVERLAP_SPOT = Vector2(121, 160)
const SECOND_OVERLAP_SPOT = Vector2(123, 200)
const BOX_SPOT = Vector2(400, 200)

static func run(runner: Node) -> void:
	if not FileAccess.file_exists(JournalTests.PACK_PATH):
		print("SKIP: no retail pack at " + JournalTests.PACK_PATH)
		return
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var harness = JournalTests.Harness.new()
	harness.attach(runner, "rrs", ShellTestSupport.SharedPacks.open_path(JournalTests.PACK_PATH), SAVE_DIRECTORY, RrsAssets.NATIVE_SIZE)
	harness.module = RrsModule.new()
	harness.start_module()
	_test_first_lists(runner, harness)
	_test_cuts(runner, harness)
	_test_reminders(runner, harness)
	_test_regions(runner, harness)
	_test_music(runner, harness)
	_test_print(runner, harness)
	_test_dropped_print(runner, harness)
	_test_overlays_and_keyboard(runner, harness)
	harness.stop()
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)

static func _sounds(steps: Array) -> Array:
	return steps.map(func(entry): return str(entry.sound))

static func _enter(harness: JournalTests.Harness, room: int) -> void:
	harness.enter_room(room)
	harness.run_milliseconds(STEP)

static func _hear_all(harness: JournalTests.Harness) -> Array:
	var queue = harness.screen().talker.line_queue
	var heard: Array = []
	for ii in CLIP_LIMIT:
		if not queue.is_running():
			break
		heard.append(queue.current_key)
		harness.finish_voices()
		harness.run_milliseconds(STEP)
	return heard

static func _quiet(harness: JournalTests.Harness, room: int = 1) -> RrsJournalScreen:
	_enter(harness, room)
	_hear_all(harness)
	return harness.screen()

static func _test_first_lists(runner: Node, harness: JournalTests.Harness) -> void:
	for level in JournalTests.ROOMS.size():
		_enter(harness, JournalTests.ROOMS[level])
		var screen = harness.screen()
		var introduction = _sounds(screen.table[RrsAssets.JOURNAL_FIELD_INTRODUCTIONS][level])
		runner.assert_eq(_hear_all(harness), introduction, "level %d hears its introduction" % level)
		runner.assert_true(not screen.talker.line_queue.lips.is_running(), "level %d moves no mouth" % level)
	var screen = _quiet(harness)
	harness.type("ab")
	harness.finish()
	harness.open_board()
	harness.run_milliseconds(STEP)
	screen = harness.screen()
	runner.assert_eq(_hear_all(harness), _sounds(screen.table[RrsAssets.JOURNAL_FIELD_RETURN_LINES]), "a kept story hears the return line only")

static func _test_cuts(runner: Node, harness: JournalTests.Harness) -> void:
	for input in ["key", "box", "paper"]:
		_enter(harness, 1)
		var queue = harness.screen().talker.line_queue
		var first = queue.current_key
		runner.assert_true(queue.is_running(), "the introduction runs")
		match input:
			"key":
				harness.type("a")
			"box":
				harness.click(BOX_SPOT)
			"paper":
				harness.click(JournalTests.EMPTY_PAPER_SPOT)
		harness.run_milliseconds(REGION_WAIT)
		runner.assert_true(not queue.is_running() and not harness.module.sound_handles.has(first), "a %s stops the list for good" % input)

static func _test_reminders(runner: Node, harness: JournalTests.Harness) -> void:
	for visit in 2:
		var screen = _quiet(harness)
		var reminders: Array = screen.table[RrsAssets.JOURNAL_FIELD_REMINDERS][0]
		for turn in [0, 1, 2, 0]:
			if turn == 1:
				harness.press(KEY_F1)
			else:
				harness.click(Vector2(screen.board.button_rect(RrsJournalBoard.HELPER).position))
			harness.run_milliseconds(STEP)
			runner.assert_eq(_hear_all(harness), _sounds(reminders[turn]), "visit %d reminder %d" % [visit, turn])
	var screen = _quiet(harness)
	var queue = screen.talker.line_queue
	var reminders: Array = screen.table[RrsAssets.JOURNAL_FIELD_REMINDERS][0]
	harness.run_milliseconds(RrsJournalTalker.IDLE_MILLISECONDS - PRINT_WAIT)
	runner.assert_true(not queue.is_running(), "no reminder before the idle time")
	harness.run_milliseconds(PRINT_WAIT)
	runner.assert_eq(_hear_all(harness), _sounds(reminders[0]), "idle time gives the first reminder")
	harness.press(KEY_F1)
	harness.run_milliseconds(STEP)
	runner.assert_eq(_hear_all(harness), _sounds(reminders[1]), "the helper shares the turn")
	harness.run_milliseconds(RrsJournalTalker.IDLE_MILLISECONDS / 2)
	harness.type("a")
	harness.run_milliseconds(RrsJournalTalker.IDLE_MILLISECONDS / 2 + PRINT_WAIT)
	runner.assert_true(not queue.is_running(), "input restarts the idle time")

static func _test_regions(runner: Node, harness: JournalTests.Harness) -> void:
	_enter(harness, 1)
	var screen = harness.screen()
	var queue = screen.talker.line_queue
	var opening = queue.current_key
	harness.click(SECOND_REGION_SPOT)
	runner.assert_eq(queue.current_key, opening, "the first moment is closed to regions")
	screen = _quiet(harness)
	queue = screen.talker.line_queue
	var keys: Array = screen.table[RrsAssets.JOURNAL_FIELD_REGION_LINES][1]
	harness.module.session.line_turns.clear()
	harness.run_milliseconds(REGION_WAIT)
	harness.click(SECOND_REGION_SPOT)
	var marker = screen.board.marker_actor(2)
	runner.assert_eq([queue.current_key, screen.board.marker == marker], [str(keys[0]), true], "a region speaks and shows its marker")
	runner.assert_true(not marker.drawn_cels.is_empty(), "the marker is drawn")
	harness.click(FIRST_REGION_SPOT)
	runner.assert_eq(queue.current_key, str(keys[0]), "a second region press at once changes nothing")
	harness.finish_voices()
	harness.run_milliseconds(STEP)
	runner.assert_true(screen.board.marker == null and marker.drawn_cels.is_empty(), "the marker goes with the line")
	harness.run_milliseconds(REGION_WAIT)
	harness.click(SECOND_REGION_SPOT)
	runner.assert_eq(queue.current_key, str(keys[1]), "the next line of the region")
	harness.type("a")
	runner.assert_true(screen.board.marker == null and not queue.is_running(), "a key stops the region line")
	screen = _quiet(harness)
	queue = screen.talker.line_queue
	harness.run_milliseconds(REGION_WAIT)
	harness.click(SECOND_REGION_SPOT)
	runner.assert_eq(queue.current_key, str(keys[2 % keys.size()]), "the turn goes on in the next visit")
	for spot in [[FIRST_OVERLAP_SPOT, 2], [SECOND_OVERLAP_SPOT, 1]]:
		runner.assert_eq(screen.board.region_at(Vector2i(spot[0])), spot[1], "the later row wins an overlap")

static func _test_music(runner: Node, harness: JournalTests.Harness) -> void:
	var keys: Array = []
	for level in JournalTests.ROOMS.size():
		_enter(harness, JournalTests.ROOMS[level])
		var screen = harness.screen()
		var player = harness.host.music_player
		runner.assert_true(not screen.talker.music_started, "no music during the first list")
		_hear_all(harness)
		keys.append(screen.talker.music_key)
		runner.assert_eq([player.current_key(), player.is_looping(), player.is_paused()], [screen.talker.music_key, true, false], "level %d loops its music" % level)
	runner.assert_eq(keys.size(), 3, "three levels")
	runner.assert_true(keys[0] != keys[1] and keys[1] != keys[2], "music differs by level")
	harness.module.session.music_enabled = false
	_quiet(harness)
	runner.assert_true(harness.host.music_player.is_paused(), "music is off with the setting")
	harness.module.session.music_enabled = true
	_quiet(harness)
	harness.finish()
	runner.assert_eq(harness.host.music_player.current_key(), "", "the music is gone in the room")

static func _open_preview(harness: JournalTests.Harness, by_key: bool) -> RrsJournalPrint:
	var screen = harness.screen()
	if by_key:
		harness.control(KEY_T)
	else:
		harness.click(Vector2(screen.board.button_rect(RrsJournalBoard.PRINT).position))
	_wait_for_print(harness)
	return harness.module.flow.top_screen() as RrsJournalPrint

static func _wait_for_print(harness: JournalTests.Harness) -> void:
	for ii in int(PRINT_WAIT / float(STEP)):
		harness.host.clock.advanced.emit(STEP)
	harness.step(2)

static func _test_print(runner: Node, harness: JournalTests.Harness) -> void:
	for by_key in [false, true]:
		var screen = _quiet(harness)
		harness.type("ab")
		var editor = screen.board.story.editor
		var kept = [editor.text, editor.caret]
		var overlay = _open_preview(harness, by_key)
		runner.assert_true(overlay != null, "Print opens the preview")
		if overlay == null:
			return
		runner.assert_eq(overlay.page.get_size(), RrsAssets.NATIVE_SIZE, "the page is the whole stage")
		runner.assert_true(not harness.host.text_entry_active, "the keyboard is closed in the preview")
		harness.press(KEY_ESCAPE)
		harness.step(2)
		runner.assert_true(harness.module.flow.overlays().is_empty(), "Cancel closes the preview")
		runner.assert_eq([editor.text, editor.caret], kept, "Cancel returns to the same text")
		runner.assert_true(harness.host.text_entry_active, "the keyboard comes back")
	_quiet(harness)
	harness.type("cd")
	var text = harness.screen().board.story.editor.text
	var overlay = _open_preview(harness, true)
	harness.press(KEY_ENTER)
	var directory = overlay.job.saved_directory
	runner.assert_true(overlay.job.saved, "Save succeeds")
	runner.assert_true(FileAccess.file_exists(directory.path_join(RrsAssets.JOURNAL_PRINT_IMAGE_FILE)), "Save writes the page")
	runner.assert_eq(FileAccess.get_file_as_string(directory.path_join(RrsAssets.JOURNAL_PRINT_TEXT_FILE)), text.replace("\n", TlcPrintJob.WINDOWS_NEWLINE), "Save writes the story")
	harness.press(KEY_ENTER)
	harness.step(2)
	runner.assert_true(harness.module.flow.overlays().is_empty(), "the message closes")

static func _test_dropped_print(runner: Node, harness: JournalTests.Harness) -> void:
	_quiet(harness)
	harness.control(KEY_T)
	harness.control(KEY_D)
	_wait_for_print(harness)
	runner.assert_true(harness.module.flow.overlays().is_empty(), "Done drops a Print that has not opened")
	harness.finish_voices()
	harness.run_milliseconds(STEP)
	harness.step(2)
	runner.assert_true(harness.on_room(), "Done still leaves")

static func _test_overlays_and_keyboard(runner: Node, harness: JournalTests.Harness) -> void:
	_enter(harness, 1)
	var screen = harness.screen()
	var queue = screen.talker.line_queue
	var requests: Array = []
	var record = func(active: bool): requests.append(active)
	harness.host.text_entry_requested.connect(record)
	harness.click(BOX_SPOT)
	runner.assert_true(requests.has(true), "a tap in the box asks for the keyboard")
	harness.press(KEY_ESCAPE)
	harness.step(2)
	runner.assert_true(harness.module.flow.top_screen() is RrsQuitQuestion and not harness.host.text_entry_active, "the question closes the keyboard")
	harness.module.close_overlay()
	harness.step(2)
	harness.run_milliseconds(REGION_WAIT)
	runner.assert_true(not queue.is_running(), "the line stays silent after No")
	screen = _quiet(harness)
	harness.control(KEY_P)
	harness.step(2)
	harness.run_milliseconds(RrsJournalTalker.IDLE_MILLISECONDS + PRINT_WAIT)
	runner.assert_true(not screen.talker.line_queue.is_running(), "no reminder under the options board")
	harness.module.close_overlay()
	harness.step(2)
	harness.finish()
	runner.assert_true(not harness.host.text_entry_active, "the keyboard closes on leaving")
	harness.host.text_entry_requested.disconnect(record)
