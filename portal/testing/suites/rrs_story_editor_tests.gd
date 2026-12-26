extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const EngineTextTests = preload("res://testing/suites/engine_text_tests.gd")
const ADVANCE = 3
const LINE_HEIGHT = 20
const COLUMNS = 6
const ROWS = 3
const BOX = Rect2i(100, 50, COLUMNS * ADVANCE + 8, ROWS * LINE_HEIGHT + 5)
const MIDDLE = 12

class StoryScreen extends TlcScreen:
	var view: RrsStoryView = null

	func on_key_event(event: InputEventKey) -> bool:
		return view.handle_key_event(event)

	func on_pointer(event: InputEventMouse) -> bool:
		return view.handle_pointer(event)

func run(runner: Node) -> void:
	_test_typing_and_quotes(runner)
	_test_wrapping(runner)
	_test_long_word(runner)
	_test_insertion(runner)
	_test_line_limit(runner)
	_test_length_limit(runner)
	_test_arrows(runner)
	_test_selection(runner)
	_test_deletion(runner)
	_test_prefill(runner)
	_test_view(runner)
	_test_input_flow(runner)
	_test_keyboard_request(runner)

func _editor(value: String = "", caret: int = -1) -> RrsStoryEditor:
	var editor = RrsStoryEditor.create(EngineTextTests.synthetic_font(), BOX.size, LINE_HEIGHT)
	editor.restore(value, value.length() if caret < 0 else caret)
	return editor

func _type(editor: RrsStoryEditor, value: String) -> void:
	for character in value:
		editor.type_character(character)

func _rows(editor: RrsStoryEditor) -> Array:
	var rows: Array = []
	for ii in editor.lines.count():
		rows.append(editor.lines.line_text(ii))
	return rows

func _spot(column: int, row: int) -> Vector2i:
	return Vector2i(4 + column * ADVANCE, row * LINE_HEIGHT + MIDDLE)

func _test_typing_and_quotes(runner: Node) -> void:
	var editor = _editor()
	_type(editor, "a\"'?")
	runner.assert_true(editor.text == "a“‘?" and editor.caret == 4, "straight quotes become the opening curly ones")
	runner.assert_true(RrsMacRoman.codes(editor.text) == PackedInt32Array([97, 0xd2, 0xd4, 63]), "curly quotes keep their Mac codes")
	runner.assert_true(not editor.type_character(char(9)) and not editor.type_character(char(127)) and not editor.type_character("漢") and editor.text.length() == 4, "characters outside the font are rejected")

func _test_wrapping(runner: Node) -> void:
	var editor = _editor()
	_type(editor, "aaa bb")
	runner.assert_true(_rows(editor) == ["aaa bb"], "a line is filled to its right margin")
	_type(editor, "b")
	runner.assert_true(_rows(editor) == ["aaa", "bbb"] and editor.text == "aaa bbb", "the last word moves down and the space stays in the text")
	runner.assert_true(editor.caret_offset() == Vector2i(4 + 3 * ADVANCE, LINE_HEIGHT), "the caret follows the moved word")
	editor.handle_key(KEY_BACKSPACE)
	runner.assert_true(_rows(editor) == ["aaa bb"], "a word that fits again moves back up")
	editor = _editor("aa\nb")
	runner.assert_true(_rows(editor) == ["aa", "b"], "a typed break stays")
	editor = _editor("aaa bbb")
	runner.assert_true(not editor.text.contains("\n"), "a soft break never enters the text")

func _test_long_word(runner: Node) -> void:
	var editor = _editor()
	_type(editor, "aaaaaaaab")
	runner.assert_true(_rows(editor) == ["aaaaaa", "aab"] and editor.text == "aaaaaaaab", "a long word breaks at the margin and keeps every letter")
	editor.press(_spot(COLUMNS + 4, 0))
	runner.assert_true(editor.caret_offset().y == 0, "a press past a broken word stays on its line")
	editor = _editor("aa bbbbbbbb")
	runner.assert_true(_rows(editor) == ["aa", "bbbbbb", "bb"], "a long word after a space starts on its own line")

func _test_insertion(runner: Node) -> void:
	var editor = _editor("aaa cc", 4)
	_type(editor, "b")
	runner.assert_true(editor.text == "aaa bcc" and editor.caret == 5 and _rows(editor) == ["aaa", "bcc"], "insertion in the middle lays the lines out again")
	editor = _editor("aaaa", 2)
	editor.handle_key(KEY_ENTER)
	runner.assert_true(_rows(editor) == ["aa", "aa"] and editor.caret_offset() == Vector2i(4, LINE_HEIGHT), "enter splits a line at the caret")

func _test_line_limit(runner: Node) -> void:
	var editor = _editor("a\nb\ncccccc")
	runner.assert_true(not editor.type_character("d") and editor.text == "a\nb\ncccccc", "typing stops at the end of the last line")
	editor.handle_key(KEY_ENTER)
	runner.assert_true(editor.text == "a\nb\ncccccc", "enter does nothing on the last line")
	editor = _editor("a\nb\nccc dd", 0)
	_type(editor, "x")
	editor.handle_key(KEY_ENTER)
	runner.assert_true(_rows(editor) == ["x", "a", "b", "ccc dd"] and editor.lines.visible_count() == ROWS, "insertion above may push lines out of sight, and they are kept")
	editor.handle_key(KEY_BACKSPACE)
	runner.assert_true(_rows(editor) == ["xa", "b", "ccc dd"], "pushed lines come back after a deletion")
	editor = _editor("a\nb\nc\nd", 5)
	editor.handle_key(KEY_RIGHT)
	runner.assert_true(editor.caret == 5, "the caret does not move below the last line")

func _test_length_limit(runner: Node) -> void:
	var editor = _editor("a".repeat(RrsStoryEditor.MAX_LENGTH - 1), 0)
	runner.assert_true(editor.type_character("b") and editor.text.length() == RrsStoryEditor.MAX_LENGTH, "the last character fits")
	runner.assert_true(not editor.type_character("c") and editor.text.length() == RrsStoryEditor.MAX_LENGTH, "a full story takes no more")

func _test_arrows(runner: Node) -> void:
	var editor = _editor("aaaaa\nbb\nccccc", 5)
	editor.handle_key(KEY_DOWN)
	runner.assert_true(editor.caret == 8, "down onto a shorter line goes to its end")
	editor.handle_key(KEY_DOWN)
	runner.assert_true(editor.caret == 11, "down keeps the column it has now")
	editor.handle_key(KEY_DOWN)
	runner.assert_true(editor.caret == 11, "down stops on the last line")
	editor.handle_key(KEY_UP)
	editor.handle_key(KEY_UP)
	runner.assert_true(editor.caret == 2, "up returns through the short line")
	editor.handle_key(KEY_UP)
	runner.assert_true(editor.caret == 2, "up stops on the first line")
	editor = _editor("ab", 1)
	editor.handle_key(KEY_LEFT)
	editor.handle_key(KEY_LEFT)
	runner.assert_true(editor.caret == 0, "left stops at the start")
	for ii in 3:
		editor.handle_key(KEY_RIGHT)
	runner.assert_true(editor.caret == 2 and not editor.handle_key(KEY_ESCAPE), "right stops at the end and other keys are left alone")

func _test_selection(runner: Node) -> void:
	for ends in [[1, 3], [3, 1]]:
		var editor = _editor("abcde")
		editor.press(_spot(ends[0], 0))
		editor.drag(_spot(ends[1], 0))
		runner.assert_true(editor.selection() == Vector2i(1, 3), "a drag selects in both directions")
		editor.release()
		runner.assert_true(editor.caret == 1 and editor.selection_end == 3, "release puts the caret at the start")
		_type(editor, "X")
		runner.assert_true(editor.text == "aXde" and editor.caret == 2 and not editor.has_selection(), "typing replaces the selection")
	var editor = _editor("abcde")
	editor.press(_spot(1, 0))
	editor.drag(_spot(3, 0))
	editor.drag(Vector2i(-5, MIDDLE))
	runner.assert_true(editor.selection() == Vector2i(1, 3), "a drag outside the text changes nothing")
	editor.press(_spot(2, 0) + Vector2i(1, 0))
	runner.assert_true(editor.caret == 2 and not editor.has_selection(), "a press clears the selection and lands before the letter")
	editor.press(_spot(2, 0) + Vector2i(2, 0))
	runner.assert_true(editor.caret == 3, "the right edge of a letter lands behind it")

func _test_deletion(runner: Node) -> void:
	var editor = _editor("aa\nbb\ncc")
	editor.press(_spot(1, 0))
	editor.drag(_spot(1, 2))
	editor.release()
	editor.handle_key(KEY_DELETE)
	runner.assert_true(editor.text == "ac" and editor.caret == 1, "a selection is deleted across lines")
	editor = _editor("aa\nbb", 3)
	editor.handle_key(KEY_BACKSPACE)
	runner.assert_true(editor.text == "aabb" and editor.caret == 2, "backspace joins two lines")
	editor = _editor("aa\nbb", 2)
	editor.handle_key(KEY_DELETE)
	runner.assert_true(editor.text == "aabb" and editor.caret == 2, "delete joins two lines")
	editor = _editor("ab", 0)
	editor.handle_key(KEY_BACKSPACE)
	runner.assert_true(editor.text == "ab", "backspace does nothing at the start")
	editor = _editor("ab")
	editor.handle_key(KEY_DELETE)
	runner.assert_true(editor.text == "ab", "delete does nothing at the end")

func _test_prefill(runner: Node) -> void:
	var editor = _editor()
	editor.prefill("ab\rcd")
	runner.assert_true(editor.text == "ab\ncd" and editor.caret == 3, "a prefilled text puts the caret behind its first break")
	editor.prefill("ab \rcd")
	runner.assert_true(editor.caret == 3, "a space before the break keeps the caret on the first line")
	editor.prefill("ab")
	runner.assert_true(editor.caret == 0, "without a break the caret starts at the front")

func _test_view(runner: Node) -> void:
	var view = RrsStoryView.create(EngineTextTests.synthetic_font(), BOX, LINE_HEIGHT)
	var carets: Array = []
	view.caret_changed.connect(func(point: Vector2i, shown: bool): carets.append([point, shown]))
	view.editor.restore("ab\n\ncd", 0)
	runner.assert_true(carets == [[BOX.position + Vector2i(4, 0), true]], "the caret is reported in stage coordinates")
	view.editor.press(_spot(1, 0))
	view.editor.drag(_spot(1, 2))
	runner.assert_true(carets.back()[1] == false, "the caret hides while text is selected")
	var shades: Array = view._selections.map(func(shade: TlcInkRect): return shade.rect)
	runner.assert_true(shades == [Rect2i(4 + ADVANCE, 1, ADVANCE, LINE_HEIGHT - 1), Rect2i(4, LINE_HEIGHT + 1, COLUMNS * ADVANCE, LINE_HEIGHT - 1), Rect2i(4, LINE_HEIGHT * 2 + 1, ADVANCE, LINE_HEIGHT - 1)], "the selection covers its letters, and an empty line in full")
	runner.assert_true(view._selections.back().get_index() < view._line_sprites.front().get_index(), "the selection is drawn behind the letters")
	var sprite = view._line_sprites[2]
	var rendered = EngineTextTests.synthetic_font().rendered_text("cd", RrsStoryView.TEXT_INK, false)
	runner.assert_true(Vector2i(sprite.position) + rendered.anchor == Vector2i(4, LINE_HEIGHT * 3 - RrsStoryView.BASELINE_RISE) and view._line_sprites[1].texture == null, "letters stand above the rule of their line")
	var rules = view.get_children().filter(func(child: Node): return child is TlcInkRect and child.ink == RrsStoryView.RULE_INK)
	runner.assert_true(rules.size() == ROWS and rules[0].rect == Rect2i(4, LINE_HEIGHT, COLUMNS * ADVANCE + 1, 1), "every line has a rule")
	view.free()

func _key_event(keycode: Key, unicode: int = 0, echo: bool = false) -> InputEventKey:
	var event = EngineTestSupport.key_press(keycode)
	event.unicode = unicode
	event.echo = echo
	return event

func _test_input_flow(runner: Node) -> void:
	var clock = TlcClock.new()
	var stage = EngineTestSupport.synthetic_stage()
	var flow = TlcScreenFlow.create(stage, clock)
	runner.add_child(clock)
	runner.add_child(stage)
	stage.add_child(flow)
	var screen = StoryScreen.new()
	screen.view = RrsStoryView.create(EngineTextTests.synthetic_font(), BOX, LINE_HEIGHT)
	flow.goto(screen)
	screen.add_widget(screen.view)
	var editor = screen.view.editor
	flow.handle_input(_key_event(KEY_A, "a".unicode_at(0)))
	flow.handle_input(_key_event(KEY_A, "a".unicode_at(0), true))
	flow.handle_input(_key_event(KEY_A, "a".unicode_at(0), true))
	flow.handle_input(_key_event(KEY_BACKSPACE, 0, true))
	runner.assert_true(editor.text == "aa", "held keys repeat")
	var shortcut = _key_event(KEY_P, "p".unicode_at(0))
	shortcut.ctrl_pressed = true
	runner.assert_true(not screen.view.handle_key_event(shortcut) and editor.text == "aa", "control keys are left to the screen")
	var start = Vector2(BOX.position + _spot(0, 0))
	flow.handle_input(EngineTestSupport.mouse_press(start))
	var motion = InputEventMouseMotion.new()
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	motion.position = start + Vector2(ADVANCE, 0)
	flow.handle_input(motion)
	flow.handle_input(EngineTestSupport.mouse_press(motion.position, MOUSE_BUTTON_LEFT, false))
	runner.assert_true(editor.selection() == Vector2i(0, 1) and not screen.view.selecting, "press, move and release select")
	runner.assert_true(not screen.view.handle_pointer(EngineTestSupport.mouse_press(Vector2.ZERO)), "a press outside the box is not taken")
	flow.close_all()
	for part in [stage, clock]:
		runner.remove_child(part)
		part.free()

func _test_keyboard_request(runner: Node) -> void:
	var host = TlcGameHost.new("rrs_story_editor_test", null, null, TlcStage.NATIVE_SIZE)
	var requests: Array = []
	host.text_entry_requested.connect(func(active: bool): requests.append(active))
	var view = RrsStoryView.create(EngineTextTests.synthetic_font(), BOX, LINE_HEIGHT)
	runner.add_child(view)
	view.open_keyboard(host)
	requests.clear()
	view.editor.restore("abc", 3)
	view.handle_pointer(EngineTestSupport.mouse_press(Vector2(BOX.position + _spot(1, 0))))
	runner.assert_true(requests == [true] and view.editor.caret == 1, "a tap places the caret and asks for the keyboard again")
	runner.remove_child(view)
	view.free()
	runner.assert_true(requests == [true, false] and not host.text_entry_active, "the keyboard closes with the view")
	DirAccess.remove_absolute(host.save_directory)
	host.free()
