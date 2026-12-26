extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")

const SAVE_DIRECTORY = "user://test_rrs_mirror/"
const PACK_PATH = "res://retail/rrs.tlczip"
const PLAYER = "Mirror Tester"
const SEED = 3200
const STEP_MILLISECONDS = 25
const STEP_LIMIT = 100
const LEVEL_COUNT = 12
const LEFT_CORNER = Vector2(135, 423)
const RIGHT_CORNER = Vector2(505, 479)
const REST_SPOT = Vector2(300, 200)
const HELPER_SPOT = Vector2(294, 429)
const OUTSIDE_SPOT = Vector2(20, 240)
const GAP_SPOT = Vector2(283, 450)

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: RrsModule

	func _module() -> TlcShellModule:
		return module

	func screen() -> RrsMirrorScreen:
		return module.flow.base_screen() as RrsMirrorScreen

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

	func enter_level(level: int, finished: int = 1) -> void:
		var session = module.session
		for player_name in session.profile_names():
			session.delete_profile(player_name)
		session.add_player(PLAYER)
		session.world_opened()
		session.record().mirror = level
		session.record().finished = finished
		session.random.seed = SEED + level
		open_board()

	func open_board() -> void:
		module.replace_screen("mirror")
		step(2)

	func is_right_left() -> bool:
		var round_state = screen().round_state
		return RrsMirrorRules.is_left(round_state.section(), int(screen().level_row.right_count))

	func press_answer(correct: bool) -> void:
		var left = is_right_left() == correct
		press(KEY_LEFT if left else KEY_RIGHT)

	func finish_answer() -> void:
		var board_screen = screen()
		run_until(func(): return board_screen.state != RrsMirrorScreen.State.PRESSING)
		finish_voices()
		run_milliseconds(STEP_MILLISECONDS)
		step(2)

	func on_hall() -> bool:
		var base = module.flow.base_screen()
		return base is RrsMirrorHallScreen

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var harness = Harness.new()
	harness.attach(runner, "rrs", ShellTestSupport.SharedPacks.open_path(PACK_PATH), SAVE_DIRECTORY, RrsAssets.NATIVE_SIZE)
	harness.module = RrsModule.new()
	harness.start_module()
	_test_levels(runner, harness)
	_test_press_timing(runner, harness)
	_test_lock(runner, harness)
	_test_pointer(runner, harness)
	_test_full_round(runner, harness)
	_test_unfinished_round(runner, harness)
	_test_shell_keys(runner, harness)
	harness.stop()
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)

func _test_levels(runner: Node, harness: Harness) -> void:
	var table: Dictionary = harness.module.words().table(RrsAssets.TABLE_MIRROR)
	for level in LEVEL_COUNT:
		harness.enter_level(level)
		var screen = harness.screen()
		runner.assert_true(screen != null, "level %d opens the board" % level)
		if screen == null:
			return
		var board = screen.board
		var row: Dictionary = table.levels[level]
		runner.assert_eq(board.composition.key, str(row.composition), "level %d composition" % level)
		runner.assert_true(board.left_button != null and board.right_button != null and board.buttons_on, "level %d buttons are ready" % level)
		runner.assert_eq(board.left_button.event_index, RrsMirrorBoard.EVENT_READY, "level %d left button picture" % level)
		var hidden = [board.demonstration, board.left_picture, board.right_picture]
		runner.assert_true(hidden.all(func(actor): return actor.drawn_cels.is_empty()), "level %d pictures are hidden" % level)
		for row_index in board.composition.rows.size():
			var actor = board.composition.row_actor(row_index)
			if actor != null and int(board.composition.rows[row_index].lookup_number) == RrsAssets.MIRROR_UNUSED:
				runner.assert_true(actor.drawn_cels.is_empty(), "level %d unused row %d is hidden" % [level, row_index])
		runner.assert_eq(board.sentence_section, screen.round_state.section(), "level %d sentence is the dealt section" % level)
		runner.assert_true(board.sentence.layer > board.panel.layer and not board.sentence.drawn_cels.is_empty(), "level %d sentence is in front of the panel" % level)
		var layout = harness.module.text_layout(str(row.text))
		runner.assert_eq(layout.sections.size(), int(row.left_count) + int(row.right_count), "level %d text" % level)

func _test_press_timing(runner: Node, harness: Harness) -> void:
	for correct in [true, false]:
		harness.enter_level(1)
		var screen = harness.screen()
		var left = harness.is_right_left() == correct
		var button = screen.board.left_button if left else screen.board.right_button
		var first_section = screen.round_state.section()
		var drawn: Array = []
		var record = func(event_index):
			if drawn.is_empty() or event_index != drawn.back():
				drawn.append(event_index)
		button.cel_drawing.connect(record)
		harness.press_answer(correct)
		var elapsed = 0
		while screen.state == RrsMirrorScreen.State.PRESSING and elapsed < 1000:
			harness.run_milliseconds(STEP_MILLISECONDS)
			elapsed += STEP_MILLISECONDS
		button.cel_drawing.disconnect(record)
		runner.assert_eq(drawn + [button.event_index], [2, 3, 1], "a press shows ready, pressed, dim")
		runner.assert_true(elapsed >= 250 and elapsed <= 300, "the answer counts after 250 ms, was %d" % elapsed)
		var sound = RrsAssets.MIRROR_RIGHT_SOUND if correct else RrsAssets.MIRROR_WRONG_SOUND
		runner.assert_true(harness.played(sound), "the result sound of a %s answer" % ("right" if correct else "wrong"))
		harness.run_milliseconds(STEP_MILLISECONDS)
		runner.assert_true(screen.board.sentence_section == first_section and not harness.played(RrsAssets.MIRROR_NEXT_SOUND), "the next sentence waits for the result sound")
		harness.finish_answer()
		runner.assert_true(screen.board.sentence_section != first_section and harness.played(RrsAssets.MIRROR_NEXT_SOUND), "the next sentence comes with its sound")
		runner.assert_true(screen.board.buttons_on and button.event_index == RrsMirrorBoard.EVENT_READY, "both buttons are ready again")

func _test_lock(runner: Node, harness: Harness) -> void:
	harness.enter_level(1)
	var screen = harness.screen()
	harness.press(KEY_LEFT)
	for moment in ["press", "result sound"]:
		harness.click(RIGHT_CORNER)
		harness.press(KEY_RIGHT)
		harness.click(OUTSIDE_SPOT)
		harness.press(KEY_ESCAPE)
		harness.module.handle_back()
		var options = EngineTestSupport.key_press(KEY_P)
		options.ctrl_pressed = true
		harness.module.flow.handle_input(options)
		harness.module.flow.handle_input(EngineTestSupport.key_press(KEY_P))
		runner.assert_true(harness.screen() == screen and harness.module.flow.overlays().is_empty(), "the lock during the %s takes nothing" % moment)
		harness.run_until(func(): return screen.state != RrsMirrorScreen.State.PRESSING)
	runner.assert_eq(screen.round_state.answers_given, 1, "one answer counted")

func _test_pointer(runner: Node, harness: Harness) -> void:
	for spot in [LEFT_CORNER, RIGHT_CORNER]:
		harness.enter_level(0)
		harness.click(spot)
		runner.assert_eq(harness.screen().state, RrsMirrorScreen.State.PRESSING, "a corner of the button at %s answers" % spot)
	for spot in [REST_SPOT, HELPER_SPOT]:
		harness.enter_level(0)
		harness.click(spot)
		harness.step(2)
		runner.assert_true(harness.screen() != null and harness.screen().state == RrsMirrorScreen.State.WAITING, "a click at %s does nothing" % spot)
	for spot in [OUTSIDE_SPOT, GAP_SPOT]:
		harness.enter_level(0)
		harness.click(spot)
		harness.step(2)
		runner.assert_true(harness.on_hall(), "a click at %s leaves to the hall" % spot)

func _test_full_round(runner: Node, harness: Harness) -> void:
	harness.enter_level(3, 0)
	var session = harness.module.session
	var screen = harness.screen()
	for ii in RrsMirrorRules.SECTIONS_PER_ROUND:
		runner.assert_true(harness.screen() == screen, "answer %d is given on the board" % ii)
		harness.press_answer(true)
		harness.finish_answer()
	runner.assert_true(harness.on_hall(), "the third answer leads to the hall")
	runner.assert_true(not session.unfinished.has("mirror"), "nothing is unfinished")
	runner.assert_eq(int(session.record().finished), 1, "finished is set")
	var result = session.commit_result()
	runner.assert_eq([int(result.get("activity_points", -1)), int(result.get("bonus_points", -1))], [30, 100], "points and bonus")

func _test_unfinished_round(runner: Node, harness: Harness) -> void:
	harness.enter_level(1, 0)
	var session = harness.module.session
	harness.press_answer(true)
	harness.finish_answer()
	harness.click(OUTSIDE_SPOT)
	harness.step(2)
	runner.assert_true(harness.on_hall() and session.unfinished.has("mirror"), "leaving after one answer keeps the round open")
	runner.assert_eq(int(session.record().finished), 1, "one answer sets finished")
	var stored = session.record().duplicate(true)
	harness.open_board()
	var screen = harness.screen()
	runner.assert_eq([screen.round_state.earned, screen.round_state.answers_given, screen.round_state.sections.size()], [0, 0, 3], "a new round is dealt")
	runner.assert_true(not RrsMirrorRules.has_demonstration(screen.level, int(session.record().finished)), "no demonstration again")
	harness.click(OUTSIDE_SPOT)
	harness.step(2)
	runner.assert_eq(session.record(), stored, "a deal without an answer keeps the stored result")

func _test_shell_keys(runner: Node, harness: Harness) -> void:
	harness.enter_level(0)
	harness.press(KEY_TAB)
	harness.step(2)
	runner.assert_true(harness.module.flow.overlays().is_empty(), "Tab does nothing")
	harness.press(KEY_ESCAPE)
	harness.step(2)
	runner.assert_true(harness.module.flow.top_screen() is RrsQuitQuestion, "Escape asks to quit")
	harness.enter_level(0)
	var options = EngineTestSupport.key_press(KEY_P)
	options.ctrl_pressed = true
	harness.module.flow.handle_input(options)
	harness.step(2)
	runner.assert_true(harness.module.flow.top_screen() is RrsOptions, "Ctrl+P opens the options board")
	harness.module.close_overlay()
	harness.step(2)
