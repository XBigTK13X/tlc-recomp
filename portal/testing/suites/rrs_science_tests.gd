extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")

const SAVE_DIRECTORY = "user://test_rrs_science/"
const PACK_PATH = "res://retail/rrs.tlczip"
const PLAYER = "Science Tester"
const SEED = 4200
const STEP_MILLISECONDS = 25
const STEP_LIMIT = 100
const ROOMS = [0, 2, 4, 6, 8, 10]
const LEFT_CORNER = Vector2(113, 423)
const RIGHT_CORNER = Vector2(525, 479)
const BETWEEN_SPOT = Vector2(320, 415)
const OUTSIDE_SPOT = Vector2(20, 240)
const BOOK_SPOT = Vector2(300, 200)
const HELPER_SPOT = Vector2(285, 450)
const READ_SPOT = Vector2(350, 450)

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: RrsModule
	var science_entries = 0
	var room_entries = 0

	func _module() -> TlcShellModule:
		return module

	func screen() -> RrsScienceScreen:
		return module.flow.base_screen() as RrsScienceScreen

	func run_milliseconds(milliseconds: int) -> void:
		for ii in int(milliseconds / float(STEP_MILLISECONDS)):
			host.clock.advanced.emit(STEP_MILLISECONDS)

	func run_until(condition: Callable) -> bool:
		for ii in STEP_LIMIT:
			if condition.call():
				return true
			run_milliseconds(STEP_MILLISECONDS)
		return condition.call()

	func played(sound_key: String) -> bool:
		return module.sound_handles.has(sound_key)

	func enter_room(room: int) -> void:
		var session = module.session
		for player_name in session.profile_names():
			session.delete_profile(player_name)
		session.add_player(PLAYER)
		session.world_opened()
		session.drop_unfinished()
		session.record().activity = room
		session.record().finished = 0
		session.random.seed = SEED + room
		open_board()

	func open_board() -> void:
		show_board()
		press(KEY_SHIFT)

	func show_board() -> void:
		module.replace_screen(RrsModule.SCIENCE_SCREEN)
		step(2)

	func is_right_left() -> bool:
		var round_state = screen().round_state
		return RrsMirrorRules.is_left(round_state.section(), int(screen().level_row.right_count))

	func press_answer(correct: bool) -> void:
		press(KEY_LEFT if is_right_left() == correct else KEY_RIGHT)

	func wait_for_result() -> void:
		var board_screen = screen()
		run_until(func(): return board_screen.state != RrsScienceScreen.State.PRESSING)

	func finish_answer() -> void:
		wait_for_result()
		finish_voices()
		run_milliseconds(STEP_MILLISECONDS)
		step(2)

	func answer(correct: bool) -> void:
		press_answer(correct)
		finish_answer()

	func leave_board() -> void:
		click(OUTSIDE_SPOT)
		step(2)

	func on_room() -> bool:
		var base = module.flow.base_screen()
		return base is RrsPlaceholderScreen and base.screen_name == RrsProgress.ENTRY_ACTIVITY_ROOM

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var harness = Harness.new()
	harness.attach(runner, "rrs", ShellTestSupport.SharedPacks.open_path(PACK_PATH), SAVE_DIRECTORY, RrsAssets.NATIVE_SIZE)
	harness.module = RrsModule.new()
	harness.start_module()
	_test_rooms(runner, harness)
	_test_press_timing(runner, harness)
	_test_lock(runner, harness)
	_test_input(runner, harness)
	_test_full_round(runner, harness)
	_test_unfinished_round(runner, harness)
	_test_leaving_in_lock(runner, harness)
	_test_shell_keys(runner, harness)
	_test_entry_from_room(runner, harness)
	harness.stop()
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)

func _test_rooms(runner: Node, harness: Harness) -> void:
	var levels: Array = harness.module.words().table(RrsAssets.TABLE_SCIENCE)[RrsAssets.SCIENCE_FIELD_LEVELS]
	for room in ROOMS:
		harness.enter_room(room)
		var screen = harness.screen()
		runner.assert_true(screen != null, "room %d opens the board" % room)
		if screen == null:
			return
		var board = screen.board
		runner.assert_eq(board.composition.key, str(levels[room].composition), "room %d composition" % room)
		var parts = [board.helper, board.read_button, board.left_button, board.right_button, board.picture]
		runner.assert_true(parts.all(func(actor): return actor != null and not actor.drawn_cels.is_empty()), "room %d shows its parts" % room)
		var unused = 0
		for row_index in board.composition.rows.size():
			var actor = board.composition.row_actor(row_index)
			if actor != null and int(board.composition.rows[row_index].lookup_number) == RrsAssets.SCIENCE_UNUSED:
				unused += 1
				runner.assert_true(actor.drawn_cels.is_empty(), "room %d unused row %d is hidden" % [room, row_index])
		runner.assert_eq(unused, 2, "room %d has two unused rows" % room)
		runner.assert_eq([board.passage_section, board.picture.event_index], [screen.round_state.section(), screen.round_state.section()], "room %d passage and picture" % room)
		runner.assert_true(board.passage.layer > board.picture.layer and not board.passage.drawn_cels.is_empty(), "room %d text is in front" % room)

func _test_press_timing(runner: Node, harness: Harness) -> void:
	for correct in [true, false]:
		harness.enter_room(2)
		var screen = harness.screen()
		var button = screen.board.left_button if harness.is_right_left() == correct else screen.board.right_button
		var first_section = screen.round_state.section()
		var drawn: Array = []
		var record = func(event_index):
			if drawn.is_empty() or event_index != drawn.back():
				drawn.append(event_index)
		button.cel_drawing.connect(record)
		harness.press_answer(correct)
		var elapsed = 0
		while screen.state == RrsScienceScreen.State.PRESSING and elapsed < 1000:
			harness.run_milliseconds(STEP_MILLISECONDS)
			elapsed += STEP_MILLISECONDS
		button.cel_drawing.disconnect(record)
		runner.assert_eq(drawn + [button.event_index], [2, 3, 1], "a press shows ready, pressed, dim")
		runner.assert_true(elapsed >= 67 and elapsed <= 125, "the answer counts after about 67 ms, was %d" % elapsed)
		var sound = RrsAssets.SCIENCE_RIGHT_SOUND if correct else RrsAssets.SCIENCE_WRONG_SOUND
		runner.assert_true(harness.played(sound), "the result sound of a %s answer" % ("right" if correct else "wrong"))
		harness.run_milliseconds(STEP_MILLISECONDS)
		runner.assert_true(screen.board.passage_section == first_section and not harness.played(RrsAssets.SCIENCE_NEXT_SOUND), "the next passage waits for the result sound")
		harness.finish_answer()
		runner.assert_true(screen.board.passage_section != first_section and harness.played(RrsAssets.SCIENCE_NEXT_SOUND), "the next passage comes with its sound")
		runner.assert_eq(screen.board.picture.event_index, screen.board.passage_section, "the next picture comes with it")
		runner.assert_true(screen.board.buttons_on and button.event_index == RrsScienceBoard.EVENT_READY, "both buttons are ready again")

func _test_lock(runner: Node, harness: Harness) -> void:
	harness.enter_room(2)
	var screen = harness.screen()
	harness.press(KEY_LEFT)
	for moment in ["press", "result sound"]:
		harness.click(RIGHT_CORNER)
		harness.click(BOOK_SPOT)
		harness.press(KEY_RIGHT)
		harness.press(KEY_ESCAPE)
		harness.module.handle_back()
		var options = EngineTestSupport.key_press(KEY_P)
		options.ctrl_pressed = true
		harness.module.flow.handle_input(options)
		harness.step(2)
		runner.assert_true(harness.screen() == screen and harness.module.flow.overlays().is_empty(), "the lock during the %s takes nothing" % moment)
		harness.wait_for_result()
	runner.assert_eq(screen.round_state.answered.count(true), 1, "one answer counted")
	harness.leave_board()
	runner.assert_true(harness.on_room(), "a click outside leaves in the lock")

func _test_input(runner: Node, harness: Harness) -> void:
	for spot in [LEFT_CORNER, RIGHT_CORNER]:
		harness.enter_room(0)
		harness.click(spot)
		runner.assert_eq(harness.screen().state, RrsScienceScreen.State.PRESSING, "a corner of the button at %s answers" % spot)
	for key in [KEY_LEFT, KEY_RIGHT]:
		harness.enter_room(0)
		harness.press(key)
		runner.assert_eq(harness.screen().state, RrsScienceScreen.State.PRESSING, "the arrow key %d answers" % key)
	for spot in [BOOK_SPOT, HELPER_SPOT, READ_SPOT]:
		harness.enter_room(0)
		harness.click(spot)
		harness.step(2)
		runner.assert_true(harness.screen() != null and harness.screen().state == RrsScienceScreen.State.WAITING, "a click at %s stays" % spot)
	for spot in [OUTSIDE_SPOT, BETWEEN_SPOT]:
		harness.enter_room(0)
		harness.click(spot)
		harness.step(2)
		runner.assert_true(harness.on_room(), "a click at %s leaves to the room" % spot)

func _test_full_round(runner: Node, harness: Harness) -> void:
	harness.enter_room(4)
	var session = harness.module.session
	var screen = harness.screen()
	var entries: Array = []
	var record = func(changed):
		if changed is RrsPlaceholderScreen:
			entries.append(changed.screen_name)
	harness.module.flow.screen_changed.connect(record)
	for ii in RrsMirrorRules.SECTIONS_PER_ROUND:
		runner.assert_true(harness.screen() == screen, "answer %d is given on the board" % ii)
		harness.answer(true)
	harness.module.flow.screen_changed.disconnect(record)
	runner.assert_true(harness.on_room(), "the third answer leads to the room")
	runner.assert_eq(entries, [RrsProgress.ENTRY_ACTIVITY_ROOM], "the room opens once")
	runner.assert_true(not session.unfinished.has(RrsModule.SCIENCE_SCREEN), "nothing is unfinished")
	runner.assert_eq(int(session.record().finished), 1, "finished is set")
	var result = session.commit_result()
	runner.assert_eq([int(result.get("activity_points", -1)), int(result.get("bonus_points", -1))], [30, 100], "points and bonus")

func _test_unfinished_round(runner: Node, harness: Harness) -> void:
	harness.enter_room(6)
	var session = harness.module.session
	var sections = harness.screen().round_state.sections.duplicate()
	harness.leave_board()
	harness.open_board()
	runner.assert_eq([harness.screen().round_state.sections, harness.screen().board.passage_section], [sections, sections[0]], "leaving without an answer keeps the first passage")
	harness.answer(true)
	harness.leave_board()
	runner.assert_eq(int(session.record().finished), 0, "one answer does not finish")
	harness.open_board()
	var screen = harness.screen()
	runner.assert_eq([screen.round_state.sections, screen.board.passage_section, screen.round_state.earned], [sections, sections[1], 10], "the round comes back")
	harness.answer(true)
	harness.answer(true)
	var result = session.commit_result()
	runner.assert_eq([int(result.get("activity_points", -1)), int(session.record().finished)], [30, 1], "all three answers count")

func _test_leaving_in_lock(runner: Node, harness: Harness) -> void:
	harness.enter_room(8)
	var session = harness.module.session
	harness.press(KEY_LEFT)
	harness.leave_board()
	runner.assert_eq(session.unfinished[RrsModule.SCIENCE_SCREEN].answered.count(true), 0, "leaving mid-press keeps the passage open")
	harness.enter_room(8)
	harness.answer(true)
	harness.answer(true)
	harness.press_answer(true)
	harness.wait_for_result()
	harness.leave_board()
	runner.assert_true(not session.unfinished.has(RrsModule.SCIENCE_SCREEN) and int(session.record().finished) == 1, "leaving in the third result sound is a finished round")

func _test_shell_keys(runner: Node, harness: Harness) -> void:
	harness.enter_room(0)
	harness.press(KEY_TAB)
	harness.step(2)
	runner.assert_true(harness.module.flow.overlays().is_empty(), "Tab does nothing")
	harness.press(KEY_ESCAPE)
	harness.step(2)
	runner.assert_true(harness.module.flow.top_screen() is RrsQuitQuestion, "Escape asks to quit")
	harness.enter_room(0)
	var options = EngineTestSupport.key_press(KEY_P)
	options.ctrl_pressed = true
	harness.module.flow.handle_input(options)
	harness.step(2)
	runner.assert_true(harness.module.flow.top_screen() is RrsOptions, "Ctrl+P opens the options board")
	harness.module.close_overlay()
	harness.step(2)

func _test_entry_from_room(runner: Node, harness: Harness) -> void:
	harness.enter_room(2)
	harness.leave_board()
	harness.click(OUTSIDE_SPOT)
	harness.step(2)
	runner.assert_true(harness.screen() != null, "the room opens the board")
