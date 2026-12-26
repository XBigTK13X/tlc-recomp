extends RefCounted

const EngineTextTests = preload("res://testing/suites/engine_text_tests.gd")
const INK = 7
const BLUE = 9
const ADVANCE = 3
const ASCENT = 3
const TOP = 20
const LEFT = 10
const LINE_HEIGHT = 10
const FIRST_GLYPH_ROW = TOP + LINE_HEIGHT - ASCENT
const FIRST_UNDERLINE_ROW = TOP + LINE_HEIGHT + 2
const WIDE = 300

var _font: TlcBitmapFont

func run(runner: Node) -> void:
	_font = EngineTextTests.synthetic_font()
	_test_baselines_and_blank_lines(runner)
	_test_wrap_widths(runner)
	_test_marks_count_in_the_wrap(runner)
	_test_long_word(runner)
	_test_centering(runner)
	_test_underline(runner)
	_test_marks_carry_over(runner)
	_test_board(runner)
	_test_sections_and_hot_rectangles(runner)
	_test_label_and_actor(runner)
	_test_mac_roman(runner)

func _block(lines: Array, width: int, alignment: String = "left", skipped_lines: int = 0, mark: String = "~") -> Dictionary:
	var runs: Array = []
	for line in lines:
		var pieces: Array = []
		if not line.is_empty():
			for piece in line.split(mark):
				pieces.append({"text": piece})
		runs.append(pieces)
	return {"command": "text", "rectangle": [LEFT, TOP, LEFT + width, TOP + 1], "skipped_lines": float(skipped_lines), "line_height": float(LINE_HEIGHT), "alignment": alignment, "lines": runs}

func _draw(commands: Array, kind: String = "screen") -> RrsTextLayout:
	var layout = {"kind": kind, "sections": [{"section": [1.0, 0.0], "commands": commands}]}
	return RrsTextLayout.create(_font, layout, 1, 0, INK, BLUE)

func _points(drawn: RrsTextLayout) -> Array:
	return EngineTextTests.ink_points(drawn.image, -drawn.origin)

func _row(drawn: RrsTextLayout, row: int) -> Array:
	var columns: Array = []
	for point in _points(drawn):
		if point.y == row:
			columns.append(point.x)
	return columns

func _ink_at(drawn: RrsTextLayout, point: Vector2i) -> int:
	return int(round(drawn.image.get_pixelv(point - drawn.origin).r * 255.0))

func _test_baselines_and_blank_lines(runner: Node) -> void:
	var drawn = _draw([_block(["A", "", "A"], WIDE)])
	runner.assert_true(_points(drawn) == [Vector2i(LEFT, FIRST_GLYPH_ROW), Vector2i(LEFT, FIRST_GLYPH_ROW + 2 * LINE_HEIGHT)], "the first baseline is one line below the top and a blank line takes a line height")
	var skipped = _draw([_block(["A"], WIDE, "left", 2)])
	runner.assert_true(_points(skipped) == [Vector2i(LEFT, FIRST_GLYPH_ROW + 2 * LINE_HEIGHT)], "skipped lines move the first baseline down")

func _test_wrap_widths(runner: Node) -> void:
	var exact = _draw([_block(["AA AA"], 5 * ADVANCE)])
	runner.assert_true(_row(exact, FIRST_GLYPH_ROW) == [10, 13, 19, 22], "a screen line as wide as the block stays on one line")
	var wrapped = _draw([_block(["AA   AA"], 5 * ADVANCE)])
	runner.assert_true(_row(wrapped, FIRST_GLYPH_ROW) == [10, 13] and _row(wrapped, FIRST_GLYPH_ROW + LINE_HEIGHT) == [10, 13], "a wider line breaks after its last space")

func _test_marks_count_in_the_wrap(runner: Node) -> void:
	var drawn = _draw([_block(["AA ~AA"], 5 * ADVANCE)])
	runner.assert_true(_row(drawn, FIRST_GLYPH_ROW) == [10, 13] and _row(drawn, FIRST_GLYPH_ROW + LINE_HEIGHT) == [10, 13], "a line that fits without its mark breaks early because the mark counts, and the mark takes no room when drawn")

func _test_long_word(runner: Node) -> void:
	var drawn = _draw([_block(["AAAAA"], 3 * ADVANCE)])
	runner.assert_true(_row(drawn, FIRST_GLYPH_ROW) == [10, 13, 16] and _row(drawn, FIRST_GLYPH_ROW + LINE_HEIGHT) == [10, 13], "a word wider than the block breaks inside the word")

func _test_centering(runner: Node) -> void:
	var drawn = _draw([_block(["AA"], 11, "center")])
	runner.assert_true(_row(drawn, FIRST_GLYPH_ROW) == [12, 15], "a centred line starts at half the free room, rounded down")
	var marked = _draw([_block(["~AA~"], 6 * ADVANCE, "center")])
	runner.assert_true(_row(marked, FIRST_GLYPH_ROW) == [13, 16], "the marks count in the centring width")

func _test_underline(runner: Node) -> void:
	var drawn = _draw([_block(["~AA ~A"], WIDE)])
	runner.assert_true(_row(drawn, FIRST_UNDERLINE_ROW) == range(10, 17), "the underline is under the drawn run without its trailing space, one pixel past its width")
	runner.assert_true(_row(drawn, FIRST_UNDERLINE_ROW - 1).is_empty() and _row(drawn, FIRST_UNDERLINE_ROW + 1).is_empty(), "the underline is one row, two pixels below the baseline")
	runner.assert_true(_row(drawn, FIRST_GLYPH_ROW) == [10, 13, 19], "the pen passes the trailing space of the underlined run")

func _test_marks_carry_over(runner: Node) -> void:
	var commands = [_block(["~A", "A"], WIDE), _block(["A~ A"], WIDE, "left", 2)]
	var drawn = _draw(commands)
	var second_block_row = FIRST_UNDERLINE_ROW + 2 * LINE_HEIGHT
	runner.assert_true(_row(drawn, FIRST_UNDERLINE_ROW + LINE_HEIGHT) == range(10, 14), "an underline carries over to the next line")
	runner.assert_true(_row(drawn, second_block_row) == range(10, 14), "it carries over to the next block and ends at the closing mark")
	var again = _draw([_block(["A"], WIDE)])
	runner.assert_true(_row(again, FIRST_UNDERLINE_ROW).is_empty(), "every draw starts without a mark")

func _test_board(runner: Node) -> void:
	var drawn = _draw([_block(["A|A|A"], WIDE, "left", 3, "|")], "board")
	var row = FIRST_GLYPH_ROW + 50
	runner.assert_true(_row(drawn, row) == [82, 85, 88], "a board block is moved right and down and ignores its skipped lines")
	runner.assert_true(_ink_at(drawn, Vector2i(82, row)) == INK and _ink_at(drawn, Vector2i(85, row)) == BLUE and _ink_at(drawn, Vector2i(88, row)) == INK, "the bar switches between the two inks")
	runner.assert_true(_row(drawn, FIRST_UNDERLINE_ROW + 50).is_empty(), "the board does not underline")
	var exact = _draw([_block(["AA AA"], 5 * ADVANCE + 4, "left", 0, "|")], "board")
	runner.assert_true(_row(exact, row) == [82, 85] and _row(exact, row + LINE_HEIGHT) == [82, 85], "the board breaks a line that is as wide as the block")

func _test_sections_and_hot_rectangles(runner: Node) -> void:
	var spot = {"command": "hot_spot", "rectangle": [1.0, 2.0, 31.0, float(TOP + LINE_HEIGHT)]}
	var layout = {"kind": "screen", "sections": [{"section": [1.0, 0.0], "commands": [_block(["A"], WIDE)]}, {"section": [2.0, 0.0], "commands": [spot, _block(["AA"], WIDE)]}]}
	var second = RrsTextLayout.create(_font, layout, 2, 0, INK, BLUE)
	runner.assert_true(_row(second, FIRST_GLYPH_ROW) == [10, 13], "only the asked section is drawn")
	runner.assert_true(second.hot_rectangles == [Rect2i(1, 2, 30, TOP + 2 * LINE_HEIGHT - 2)], "the bottom of a hot rectangle moves down to the next whole line of the text")
	runner.assert_true(RrsTextLayout.find_section(layout, 0) == layout.sections[0], "section 0 is the first")

func _test_label_and_actor(runner: Node) -> void:
	var drawn = _draw([_block(["AA"], WIDE)])
	var sprite = drawn.create_sprite()
	runner.assert_true(Vector2i(sprite.position) == Vector2i(LEFT, FIRST_GLYPH_ROW) and sprite.texture == drawn.texture and sprite.use_parent_material, "the label sits where the text is and draws through the stage shader")
	var actor = TlcActor.new()
	actor.load_sheet(drawn.create_sheet())
	actor.base_position = drawn.origin
	actor.show_frame(0, 0)
	runner.assert_true(actor.is_opaque_at(Vector2i(LEFT, FIRST_GLYPH_ROW)) and not actor.is_opaque_at(Vector2i(LEFT + 1, FIRST_GLYPH_ROW)), "the one-cel sheet draws the same picture as an actor")
	sprite.free()
	actor.free()

func _test_mac_roman(runner: Node) -> void:
	var text = "A%s%s%s" % [String.chr(0x201c), String.chr(0x201d), String.chr(0x2019)]
	runner.assert_true(RrsMacRoman.codes(text) == PackedInt32Array([65, 0xd2, 0xd3, 0xd5]), "characters map back to their Mac Roman glyph codes")
