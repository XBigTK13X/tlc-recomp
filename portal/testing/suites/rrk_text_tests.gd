extends RefCounted

const INK = 9
const POINT = Vector2i(20, 40)
const SIZE = 20
var _events: Array = []

func run(runner: Node) -> void:
	_test_block_wrap(runner)
	_test_block_layout(runner)
	_test_field(runner)
	_test_keyboard(runner)

static func test_font_bytes() -> PackedByteArray:
	return ThemeDB.fallback_font.data

static func test_face() -> RrkTextFace:
	return RrkTextFace.create(TlcPack.font_file_from_bytes(test_font_bytes()), SIZE)

func _runs(text: String, centered: bool = false, underline: bool = false) -> Array[TlcTextBlock.Run]:
	var runs: Array[TlcTextBlock.Run] = [TlcTextBlock.text_run(text, INK, underline, centered)]
	return runs

func _test_block_wrap(runner: Node) -> void:
	var face = test_face()
	var words = ["one", "two", "three", "four"]
	var sentence = " ".join(words)
	var width = face.measure("one two") + 2
	var block = RrkTextBlock.make(face, _runs(sentence), width, POINT)
	runner.assert_true(block.line_count() >= 2, "text wraps at spaces to the width")
	var all_fit = true
	for rect in block.line_rects():
		all_fit = all_fit and rect.size.x <= width
	runner.assert_true(all_fit, "no wrapped line is wider than the width")
	var wide = RrkTextBlock.make(face, _runs(sentence), face.measure(sentence) + 10, POINT)
	runner.assert_true(wide.line_count() == 1, "text that fits stays on one line")
	var forced = RrkTextBlock.make(face, _runs("a\nb"), 500, POINT)
	runner.assert_true(forced.line_count() == 2, "a line feed breaks the line")
	runner.assert_true(block.line_advance() == face.line_height() - TlcTextBlock.DEFAULT_LINE_ADJUSTMENT and block.text_size().y == block.line_count() * block.line_advance(), "lines advance by the face height less the adjustment")
	for node in [block, wide, forced]:
		node.free()

func _test_block_layout(runner: Node) -> void:
	var face = test_face()
	var tabbed = RrkTextBlock.make(face, _runs("a\tb"), 500, POINT)
	runner.assert_true(tabbed.end_pen().x - POINT.x == TlcTextBlock.TAB_WIDTH + face.advance(98), "a tab advances to the next tab stop")
	var left = RrkTextBlock.make(face, _runs("ab"), 300, POINT)
	var middle = RrkTextBlock.make(face, _runs("ab", true), 300, POINT)
	runner.assert_true(left.line_rect(0).position.x == POINT.x and middle.line_rect(0).position.x == POINT.x + (300 - face.measure("ab")) / 2, "a centered run centers its line in the width")
	var mixed_runs: Array[TlcTextBlock.Run] = [TlcTextBlock.text_run("ab", INK), TlcTextBlock.text_run("cd", 4, true)]
	var mixed = RrkTextBlock.make(face, mixed_runs, 300, POINT)
	runner.assert_true(mixed.line_count() == 1 and mixed.end_pen().x - POINT.x == face.measure("abcd"), "runs of different ink continue on one line")
	var plain = RrkTextBlock.make(face, _runs("ab"), 300, POINT)
	var underlined = RrkTextBlock.make(face, _runs("ab", false, true), 300, POINT)
	runner.assert_true(underlined.image.get_data() != plain.image.get_data(), "an underlined run draws its line")
	var rows = underlined.image.get_height()
	var lowest = -1
	for row in rows:
		for column in underlined.image.get_width():
			if underlined.image.get_pixel(column, row).a > 0.5:
				lowest = row
	runner.assert_true(lowest - underlined.anchor.y >= face.underline_top(), "the underline sits below the baseline")
	for node in [tabbed, left, middle, mixed, plain, underlined]:
		node.free()

func _field(length_limit: int, width_limit: int) -> RrkTextField:
	var field = RrkTextField.make(test_face(), INK, POINT, length_limit, width_limit)
	field.key_accepted.connect(func(): _events.append("key"))
	field.submitted.connect(func(value: String): _events.append("submitted " + value))
	field.cancelled.connect(func(): _events.append("cancelled"))
	_events.clear()
	return field

func _type(field: RrkTextField, value: String) -> void:
	for character in value:
		field.handle_character(character)

func _test_field(runner: Node) -> void:
	var field = _field(6, 1000)
	_type(field, "Ab 1!z")
	runner.assert_true(field.text == "AB Z", "typing keeps letters upper case and spaces and drops other characters")
	runner.assert_true(not field.handle_character("") and not field.handle_character("AB"), "only single characters are typed")
	_type(field, "qqqqq")
	runner.assert_true(field.text == "AB ZQQ", "the length limit stops typing")
	field.handle_key(KEY_BACKSPACE)
	runner.assert_true(field.text == "AB ZQ", "backspace deletes one character")
	_events.clear()
	field.handle_key(KEY_ENTER)
	runner.assert_true(_events == ["key", "submitted AB ZQ"], "enter submits the name")
	field.free()
	var advance = test_face().advance(77)
	var narrow = _field(20, advance * 2 + 1)
	_type(narrow, "MMMMM")
	runner.assert_true(narrow.text == "MMM", "typing stops once the text reaches the width limit")
	narrow.free()
	var empty = _field(3, 100)
	empty.handle_key(KEY_BACKSPACE)
	runner.assert_true(empty.text == "" and _events.is_empty(), "backspace on empty text does nothing")
	empty.free()

func _test_keyboard(runner: Node) -> void:
	var host = TlcGameHost.new("rrk_text_test", null, null, TlcStage.NATIVE_SIZE)
	var requests: Array = []
	host.text_entry_requested.connect(func(active: bool): requests.append(active))
	var field = _field(10, 1000)
	runner.add_child(field)
	field.open_keyboard(host)
	runner.remove_child(field)
	field.free()
	runner.assert_true(requests == [true, true, false] and not host.text_entry_active, "the name field requests the keyboard and releases it")
	DirAccess.remove_absolute(host.save_directory)
	host.free()
