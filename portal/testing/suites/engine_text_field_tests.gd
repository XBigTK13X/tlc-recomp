extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const EngineTextTests = preload("res://testing/suites/engine_text_tests.gd")
const INK = 7
const POINT = Vector2i(20, 40)

class FieldScreen extends TlcScreen:
	var field: TlcTextField = null
	var keys: Array = []
	var characters: Array = []

	func on_key(keycode: Key) -> void:
		keys.append(keycode)
		if field != null:
			field.handle_key(keycode)

	func on_character(character: String) -> void:
		characters.append(character)
		if field != null:
			field.handle_character(character)

	func on_tick() -> void:
		if field != null:
			field.tick()

var _events: Array = []

func run(runner: Node) -> void:
	_test_typing(runner)
	_test_limits(runner)
	_test_signals(runner)
	_test_caret(runner)
	_test_keyboard_request(runner)

func _field(length_limit: int, width_limit: int) -> TlcTextField:
	var field = TlcTextField.create_field(EngineTextTests.synthetic_font(), INK, POINT, length_limit, width_limit)
	field.key_accepted.connect(func(): _events.append("key"))
	field.submitted.connect(func(value: String): _events.append("submitted " + value))
	field.cancelled.connect(func(): _events.append("cancelled"))
	_events.clear()
	return field

func _type(field: TlcTextField, value: String) -> void:
	for character in value:
		field.handle_character(character)

func _key_event(keycode: Key, unicode: int) -> InputEventKey:
	var event = EngineTestSupport.key_press(keycode)
	event.unicode = unicode
	return event

func _test_typing(runner: Node) -> void:
	var clock = TlcClock.new()
	var stage = EngineTestSupport.synthetic_stage()
	var flow = TlcScreenFlow.create(stage, clock)
	runner.add_child(clock)
	runner.add_child(stage)
	stage.add_child(flow)
	var screen = FieldScreen.new()
	flow.goto(screen)
	screen.field = _field(10, 1000)
	screen.add_text_label(screen.field)
	flow.handle_input(_key_event(KEY_A, "A".unicode_at(0)))
	flow.handle_input(_key_event(KEY_A, "a".unicode_at(0)))
	flow.handle_input(_key_event(KEY_1, "!".unicode_at(0)))
	flow.handle_input(_key_event(KEY_SPACE, " ".unicode_at(0)))
	flow.handle_input(_key_event(KEY_NONE, "z".unicode_at(0)))
	flow.handle_input(_key_event(KEY_SHIFT, 0))
	runner.assert_true(screen.field.text == "Aa! z", "typed text keeps case, punctuation and spaces")
	runner.assert_true(screen.keys == [KEY_A, KEY_A, KEY_1, KEY_SPACE, "Z".unicode_at(0), KEY_SHIFT], "on_key values are unchanged, including the upper-cased unicode fallback")
	runner.assert_true(screen.characters == ["A", "a", "!", " ", "z"], "on_character receives only events that carry a character")
	flow.close_all()
	for part in [stage, clock]:
		runner.remove_child(part)
		part.free()

func _test_limits(runner: Node) -> void:
	var field = _field(3, 1000)
	_type(field, "aaaa")
	runner.assert_true(field.text == "aaa" and _events.size() == 3, "the maximum length holds without a signal for the rejected key")
	field.free()
	var advance = EngineTextTests.synthetic_font().measure("a")
	field = _field(20, advance * 2 + 1)
	_type(field, "aaaaa")
	runner.assert_true(field.text == "aaa", "a key is accepted only while the text is narrower than the maximum pen width")
	field.free()
	field = _field(5, 1000)
	runner.assert_true(not field.handle_character(char(9)) and not field.handle_character(char(127)) and not field.handle_character(char(233)) and field.text == "", "unprintable characters are rejected")
	field.free()

func _test_signals(runner: Node) -> void:
	var field = _field(10, 1000)
	field.handle_key(KEY_BACKSPACE)
	runner.assert_true(field.text == "" and _events.is_empty(), "backspace on empty text does nothing")
	_type(field, "Ab")
	_events.clear()
	field.handle_key(KEY_BACKSPACE)
	runner.assert_true(field.text == "A" and _events == ["key"], "backspace deletes one character and reports the key")
	_events.clear()
	field.handle_key(KEY_ENTER)
	field.handle_key(KEY_KP_ENTER)
	runner.assert_true(_events == ["key", "submitted A", "key", "submitted A"], "both enter keys submit the text")
	_events.clear()
	field.handle_key(KEY_ESCAPE)
	runner.assert_true(_events == ["cancelled"] and field.text == "A", "escape cancels without a key click")
	runner.assert_true(not field.handle_key(KEY_LEFT), "other keys are not consumed")
	field.free()

func _test_caret(runner: Node) -> void:
	var font = EngineTextTests.synthetic_font()
	var field = _field(10, 1000)
	var start = POINT + Vector2i(TlcTextField.DEFAULT_CARET_GAP, -font.ascent())
	runner.assert_true(field.caret_rect() == Rect2i(start, TlcTextField.DEFAULT_CARET_SIZE), "the caret starts at the field origin")
	_type(field, "aa")
	var moved = start + Vector2i(font.measure("aa"), 0)
	runner.assert_true(field.caret_rect().position == moved and Vector2i(field.position + field.caret.position) == moved, "the caret follows the end of the text")
	var seen: Array = []
	for ii in TlcTextField.DEFAULT_BLINK_TICKS * 4:
		seen.append(field.caret.visible)
		field.tick()
	runner.assert_true(seen == [true, true, false, false, true, true, false, false], "the caret toggles on ticks")
	field.free()

func _test_keyboard_request(runner: Node) -> void:
	var host = TlcGameHost.new("engine_text_field_test", null, null, TlcStage.NATIVE_SIZE)
	var requests: Array = []
	host.text_entry_requested.connect(func(active: bool): requests.append(active))
	var field = _field(10, 1000)
	runner.add_child(field)
	field.open_keyboard(host)
	runner.remove_child(field)
	field.free()
	runner.assert_true(requests == [true, true, false] and not host.text_entry_active, "the field requests the keyboard and releases it when it leaves the screen")
	DirAccess.remove_absolute(host.save_directory)
	host.free()
