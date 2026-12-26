extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")

const SAVE_DIRECTORY = "user://test_rrs_journal/"
const PACK_PATH = "res://retail/rrs.tlczip"
const PLAYER = "Journal Tester"
const STEP_MILLISECONDS = 25
const ROOMS = [1, 5, 9]
const RESOURCE_FILE = "JOURNAL"
const COMPOSITIONS = [3211, 3212, 3213]
const BACKDROPS = [3211, 3213, 3212]
const EMPTY_PAPER_SPOT = Vector2(320, 30)
const ADVANCE_LIMIT = 8
const UNKNOWN_WORDS = ["qzqa", "qzqb", "qzqc", "qzqd", "qzqe", "qzqf", "qzqg", "qzqh"]

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: RrsModule

	func _module() -> TlcShellModule:
		return module

	func screen() -> RrsJournalScreen:
		return module.flow.base_screen() as RrsJournalScreen

	func run_milliseconds(milliseconds: int) -> void:
		for ii in int(milliseconds / float(STEP_MILLISECONDS)):
			host.clock.advanced.emit(STEP_MILLISECONDS)

	func enter_room(room: int) -> void:
		var session = module.session
		for player_name in session.profile_names():
			session.delete_profile(player_name)
		session.add_player(PLAYER)
		session.world_opened()
		session.drop_unfinished()
		session.record().activity = room
		session.record().finished = 0
		open_board()

	func open_board() -> void:
		module.replace_screen(RrsModule.JOURNAL_SCREEN)
		step(2)
		module.sound_handles.clear()

	func type(text: String) -> void:
		for character in text:
			var event = EngineTestSupport.key_press(KEY_SPACE if character == " " else KEY_A)
			event.unicode = character.unicode_at(0)
			module.flow.handle_input(event)

	func control(keycode: Key) -> void:
		var event = EngineTestSupport.key_press(keycode)
		event.ctrl_pressed = true
		module.flow.handle_input(event)

	func write(words: Array) -> void:
		screen().board.story.editor.restore("", 0)
		type(" ".join(words))

	func finish() -> void:
		control(KEY_D)
		finish_voices()
		run_milliseconds(STEP_MILLISECONDS)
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
	_test_layout(runner, harness)
	_test_beginnings(runner, harness)
	_test_typing_and_selection(runner, harness)
	_test_done(runner, harness)
	_test_cut_leaving(runner, harness)
	_test_results(runner, harness)
	_test_kept_story(runner, harness)
	_test_shell_keys(runner, harness)
	_test_entry_from_room(runner, harness)
	harness.stop()
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)

func _test_layout(runner: Node, harness: Harness) -> void:
	for level in ROOMS.size():
		harness.enter_room(ROOMS[level])
		var screen = harness.screen()
		runner.assert_true(screen != null, "room %d opens the journal" % ROOMS[level])
		if screen == null:
			return
		var board = screen.board
		runner.assert_eq([board.composition.key, harness.module.flow.stage.background_key], ["%s:%d" % [RESOURCE_FILE, COMPOSITIONS[level]], "%s:%d" % [RESOURCE_FILE, BACKDROPS[level]]], "composition and backdrop of level %d" % level)
		runner.assert_true(not board.passage.drawn_cels.is_empty(), "level %d shows its page text" % level)
		runner.assert_true(board.story.box.position == Vector2i(335, 154) and board.story.editor.lines.line_limit == 9, "level %d has a box of nine lines" % level)
		for button in RrsJournalBoard.BUTTONS:
			var actor = board.button_actor(button)
			runner.assert_true(not actor.drawn_cels.is_empty() and actor.event_index == RrsJournalBoard.BUTTON_REST, "level %d shows the %s button at rest" % [level, button])
		for number in RrsAssets.JOURNAL_RECORDER:
			runner.assert_true(board.composition.find_row(number) < 0, "level %d has no recorder row %d" % [level, number])
		runner.assert_true(board.composition.find_row(RrsAssets.JOURNAL_RECORDER_REGION) < 0, "level %d has no recorder region" % level)
		for region in [level * 2 + 1, level * 2 + 2]:
			var marker = board.marker_actor(region)
			runner.assert_true(marker != null and marker.drawn_cels.is_empty(), "level %d hides marker %d" % [level, region])

func _test_beginnings(runner: Node, harness: Harness) -> void:
	var list_key = str(harness.module.words().table(RrsAssets.TABLE_JOURNAL)[RrsAssets.JOURNAL_FIELD_WORD_LIST])
	var entries: Array = harness.module.text_layout(list_key).lines
	for level in ROOMS.size():
		harness.enter_room(ROOMS[level])
		var editor = harness.screen().board.story.editor
		var line = editor.lines.line_of(editor.caret)
		if level == 0:
			runner.assert_true(line == 1 and editor.caret > 0, "level 0 starts on line 2")
		elif level == 1:
			runner.assert_true(line == 0 and editor.caret > 0 and editor.text[editor.caret - 1] == " ", "level 1 starts behind the space on line 1")
		else:
			runner.assert_true(editor.text == "" and editor.caret == 0, "level 2 starts empty")
		runner.assert_eq(RrsJournalRules.score(editor.text, entries), 0, "the beginning of level %d earns nothing" % level)

func _test_typing_and_selection(runner: Node, harness: Harness) -> void:
	harness.enter_room(9)
	var board = harness.screen().board
	var editor = board.story.editor
	harness.type("ab")
	runner.assert_eq(editor.text, "ab", "typing works from the first moment")
	runner.assert_eq(board.caret.drawn_cels.back().position, board.story.caret_point(), "the caret follows the text")
	runner.assert_true(board.caret.layer > RrsAssets.JOURNAL_STORY_LAYER and board.story.get_index() == 0, "the caret is over the box")
	var left = Vector2(board.story.box.position) + Vector2(RrsStoryLines.SIDE_MARGIN, editor.line_height / 2.0)
	var right = left + Vector2(board.story.box.size.x - RrsStoryLines.SIDE_MARGIN * 2, 0)
	harness.module.flow.handle_input(EngineTestSupport.mouse_press(left))
	var motion = InputEventMouseMotion.new()
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	motion.position = right
	harness.module.flow.handle_input(motion)
	harness.module.flow.handle_input(EngineTestSupport.mouse_press(right, MOUSE_BUTTON_LEFT, false))
	runner.assert_eq(editor.selection(), Vector2i(0, 2), "press, move and release select")
	runner.assert_true(board.caret.drawn_cels.is_empty(), "the caret hides over a selection")
	harness.type("c")
	runner.assert_eq(editor.text, "c", "typing replaces the selection")
	runner.assert_true(not board.caret.drawn_cels.is_empty(), "the caret comes back")

func _test_done(runner: Node, harness: Harness) -> void:
	for by_key in [false, true]:
		harness.enter_room(1)
		var screen = harness.screen()
		var done = screen.board.button_actor(RrsJournalBoard.DONE)
		if by_key:
			harness.control(KEY_D)
		else:
			harness.click(Vector2(screen.board.button_rect(RrsJournalBoard.DONE).position))
		runner.assert_true(screen.state == RrsJournalScreen.State.LEAVING and done.state == TlcActor.ActorState.PLAYING, "Done presses the button")
		runner.assert_true(harness.module.sound_handles.has(RrsAssets.JOURNAL_LEAVE_SOUND), "Done asks for its sound")
		harness.run_milliseconds(500)
		runner.assert_true(harness.screen() == screen, "the screen waits for the sound")
		runner.assert_eq(done.event_index, RrsJournalBoard.BUTTON_REST, "the button comes to rest")
		harness.finish_voices()
		harness.run_milliseconds(STEP_MILLISECONDS)
		harness.step(2)
		runner.assert_true(harness.on_room(), "the screen leaves when the sound has ended")
		runner.assert_true(harness.module.flow.overlays().is_empty(), "nothing opened on the way")

func _test_cut_leaving(runner: Node, harness: Harness) -> void:
	for input in ["letter", "press", "Escape", "Done", "back"]:
		harness.enter_room(9)
		var screen = harness.screen()
		harness.type("ab")
		harness.control(KEY_D)
		match input:
			"letter":
				harness.type("z")
			"press":
				harness.click(EMPTY_PAPER_SPOT)
			"Escape":
				harness.press(KEY_ESCAPE)
			"Done":
				harness.control(KEY_D)
			"back":
				harness.module.handle_back()
		harness.step(2)
		runner.assert_true(harness.on_room() and harness.module.flow.overlays().is_empty(), "a %s during the sound leaves at once" % input)
		runner.assert_eq(harness.module.session.unfinished[RrsModule.JOURNAL_SCREEN].text, "ab", "the %s is not in the story" % input)

func _test_results(runner: Node, harness: Harness) -> void:
	for count in [8, 7]:
		harness.enter_room(9)
		harness.write(UNKNOWN_WORDS.slice(0, count))
		harness.finish()
		var record = harness.module.session.record()
		var expected = [320, 200, 1] if count == 8 else [280, 0, 0]
		runner.assert_eq([int(record.activity_points), int(record.bonus_points), int(record.finished)], expected, "%d unknown words" % count)
		runner.assert_eq([int(record.points_earned), int(record.points_possible)], [0, 0], "no points heading")

func _test_kept_story(runner: Node, harness: Harness) -> void:
	harness.enter_room(1)
	harness.write(UNKNOWN_WORDS)
	var editor = harness.screen().board.story.editor
	var kept = [editor.text, editor.caret]
	harness.finish()
	harness.open_board()
	editor = harness.screen().board.story.editor
	runner.assert_eq([editor.text, editor.caret], kept, "coming back shows text and caret")
	harness.write(UNKNOWN_WORDS.slice(0, 1))
	harness.finish()
	var record = harness.module.session.record()
	runner.assert_eq([int(record.activity_points), int(record.bonus_points), int(record.finished)], [320, 200, 1], "a lower score keeps the result")
	harness.open_board()
	harness.write([])
	harness.finish()
	harness.open_board()
	editor = harness.screen().board.story.editor
	runner.assert_true(editor.text != "" and editor.lines.line_of(editor.caret) == 1, "an emptied box gets its beginning again")
	harness.finish()
	var session = harness.module.session
	for ii in ADVANCE_LIMIT:
		if session.unfinished.is_empty():
			break
		session.mark_finished()
		session.advance()
	runner.assert_true(not session.unfinished.has(RrsModule.JOURNAL_SCREEN), "the next room drops the story")
	harness.enter_room(1)
	harness.finish()
	session.add_player("Second")
	runner.assert_true(not session.unfinished.has(RrsModule.JOURNAL_SCREEN), "another sign-in drops the story")

func _test_shell_keys(runner: Node, harness: Harness) -> void:
	harness.enter_room(9)
	harness.press(KEY_TAB)
	harness.step(2)
	runner.assert_true(harness.module.flow.overlays().is_empty(), "Tab does nothing")
	for keycode in [KEY_R, KEY_L, KEY_S]:
		harness.control(keycode)
	harness.step(2)
	runner.assert_true(harness.screen().board.story.editor.text == "" and harness.screen().state == RrsJournalScreen.State.WORKING, "the recorder keys do nothing")
	harness.press(KEY_ESCAPE)
	harness.step(2)
	runner.assert_true(harness.module.flow.top_screen() is RrsQuitQuestion, "Escape asks to quit")
	harness.enter_room(9)
	harness.control(KEY_P)
	harness.step(2)
	runner.assert_true(harness.module.flow.top_screen() is RrsOptions, "Ctrl+P opens the options board")
	harness.module.close_overlay()
	harness.step(2)

func _test_entry_from_room(runner: Node, harness: Harness) -> void:
	harness.enter_room(5)
	harness.finish()
	harness.click(EMPTY_PAPER_SPOT)
	harness.step(2)
	runner.assert_true(harness.screen() != null, "the room opens the journal")
