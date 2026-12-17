extends RefCounted

const INK = 9
const POINT = Vector2i(20, 40)
const SIZE = 20
const PACK_PATH = "user://rrk_text_test_pack.zip"

var _events: Array = []

func run(runner: Node) -> void:
	_test_pack_font(runner)
	_test_label(runner)
	_test_block_wrap(runner)
	_test_block_layout(runner)
	_test_field(runner)
	_test_caret(runner)
	_test_keyboard(runner)
	_test_dialog_provider(runner)

static func test_font_bytes() -> PackedByteArray:
	return ThemeDB.fallback_font.data

static func test_face() -> RrkTextFace:
	return RrkTextFace.create(TlcPack.font_file_from_bytes(test_font_bytes()), SIZE)

func _runs(text: String, centered: bool = false, underline: bool = false) -> Array[TlcTextBlock.Run]:
	var runs: Array[TlcTextBlock.Run] = [TlcTextBlock.text_run(text, INK, underline, centered)]
	return runs

func _test_pack_font(runner: Node) -> void:
	runner.assert_true(TlcPack.font_file_from_bytes(PackedByteArray()) == null, "an empty font entry is no font")
	runner.assert_true(TlcPack.font_file_from_bytes(PackedByteArray([1, 2, 3, 4, 5, 6, 7, 8])) == null, "garbage bytes are no font")
	var writer = ZIPPacker.new()
	writer.open(PACK_PATH)
	writer.start_file(TlcPack.MANIFEST_ENTRY)
	writer.write_file(JSON.stringify({"format_version": 1, "game_id": "text_test"}).to_utf8_buffer())
	writer.close_file()
	writer.start_file(TlcPack.font_file_entry("text"))
	writer.write_file(test_font_bytes())
	writer.close_file()
	writer.close()
	var pack = TlcPack.open_path(ProjectSettings.globalize_path(PACK_PATH))
	var loaded = pack.font_file("text")
	runner.assert_true(loaded != null and pack.font_file("text") == loaded, "the pack loads a font file once per key")
	runner.assert_true(pack.font_file("missing") == null, "a missing font key is null")
	pack.close()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PACK_PATH))

func _test_label(runner: Node) -> void:
	var face = test_face()
	runner.assert_true(face.line_height() == face.ascent() + face.descent() and face.line_height() > SIZE / 2, "face metrics come from the font at the pixel size")
	runner.assert_true(face.measure("AB") == face.advance(65) + face.advance(66) and face.advance(65) > 0, "measure sums the glyph advances")
	var label = RrkTextLabel.make(face, "HI", INK, POINT)
	runner.assert_true(label.rendered.measured_width == face.measure("HI") and label.texture != null, "a label renders its text to a texture")
	var inked = false
	var other_ink = false
	for row in label.rendered.image.get_height():
		for column in label.rendered.image.get_width():
			if label.rendered.is_ink(column, row):
				inked = true
				other_ink = other_ink or int(round(label.rendered.image.get_pixel(column, row).r * 255)) != INK
	runner.assert_true(inked and not other_ink, "label pixels carry the palette index and a separate alpha")
	runner.assert_true(label.position == Vector2(POINT - label.rendered.anchor), "a left label draws at its anchor")
	var centered = RrkTextLabel.make(face, "HI", INK, POINT, TlcTextLabel.Alignment.CENTER)
	runner.assert_true(Vector2i(centered.position) + centered.rendered.anchor == Vector2i(POINT.x - face.measure("HI") / 2, POINT.y + (face.ascent() - face.descent()) / 2), "a centered label centers on its anchor")
	var plain_height = label.rendered.image.get_height()
	var underlined = RrkTextLabel.make(face, "HI", INK, POINT, TlcTextLabel.Alignment.LEFT, true)
	runner.assert_true(underlined.rendered.image.get_height() > plain_height or underlined.rendered.image.get_height() == plain_height and underlined.rendered.image.get_data() != label.rendered.image.get_data(), "underline adds ink below the baseline")
	var unmarked = RrkTextLabel.make(face, "", INK, POINT)
	runner.assert_true(unmarked.rendered.measured_width == 0, "empty text measures zero")
	for node in [label, centered, underlined, unmarked]:
		node.free()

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

func _test_caret(runner: Node) -> void:
	var face = test_face()
	var field = _field(10, 1000)
	var start = POINT + Vector2i(TlcTextField.DEFAULT_CARET_GAP, -face.ascent())
	runner.assert_true(field.caret_rect() == Rect2i(start, Vector2i(RrkTextField.CARET_WIDTH, face.line_height())), "the caret starts at the field origin")
	_type(field, "AA")
	runner.assert_true(field.caret_rect().position == start + Vector2i(face.measure("AA"), 0) and Vector2i(field.position + field.caret.position) == field.caret_rect().position, "the caret follows the end of the text")
	var seen: Array = []
	for ii in TlcTextField.DEFAULT_BLINK_TICKS * 4:
		seen.append(field.caret.visible)
		field.tick()
	runner.assert_true(seen == [true, true, false, false, true, true, false, false], "the caret blinks on the 100 ms clock ticks")
	field.free()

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

func _test_dialog_provider(runner: Node) -> void:
	var face = test_face()
	var style = TlcDialogStyle.create_with_provider(face)
	runner.assert_true(style.line_advance() == face.line_height() - style.line_adjustment, "a provider style takes its line height from the face")
	runner.assert_true(style.text_width("AB\nABAB") == face.measure("ABAB"), "a provider style measures the widest line")
	var block = style.plain_block("hello world", INK, 500, POINT)
	runner.assert_true(block is RrkTextBlock and block.line_count() == 1, "a provider style builds its text blocks")
	block.free()
