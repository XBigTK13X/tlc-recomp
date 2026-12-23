extends RefCounted

const EngineTextTests = preload("res://testing/suites/engine_text_tests.gd")
const INK = 7
const OTHER_INK = 9
const ADVANCE = 3
const ASCENT = 3
const HEIGHT = 4
const WIDE = 300
const ORIGIN = Vector2i(100, 50)

func run(runner: Node) -> void:
	_test_wrap_points(runner)
	_test_explicit_breaks(runner)
	_test_tabs(runner)
	_test_centering(runner)
	_test_inks_and_underline(runner)
	_test_underline_style(runner)
	_test_long_word(runner)
	_test_end_pen_and_advance(runner)

func _block(text: String, width: int, is_centered: bool = false) -> TlcTextBlock:
	var runs: Array[TlcTextBlock.Run] = [TlcTextBlock.text_run(text, INK, false, is_centered)]
	return TlcTextBlock.create(EngineTextTests.synthetic_font(), runs, width, ORIGIN, 0)

func _widths(block: TlcTextBlock) -> Array:
	var widths: Array = []
	for rect in block.line_rects():
		widths.append(rect.size.x)
	return widths

func _points(block: TlcTextBlock) -> Array:
	return EngineTextTests.ink_points(block.image, block.anchor)

func _test_wrap_points(runner: Node) -> void:
	var exact = _block("AA AA", 5 * ADVANCE)
	runner.assert_true(exact.line_count() == 1 and _widths(exact) == [15], "a word that ends exactly at the width stays on the line")
	var wrapped = _block("AA   AA", 5 * ADVANCE)
	runner.assert_true(_widths(wrapped) == [6, 6], "a word past the width wraps at the space run and the run adds no line width")
	runner.assert_true(wrapped.line_rect(1) == Rect2i(ORIGIN + Vector2i(0, HEIGHT), Vector2i(6, HEIGHT)), "line rectangles stack by the line advance from the origin")
	runner.assert_true(_points(wrapped).has(Vector2i(0, HEIGHT)) and wrapped.text_size() == Vector2i(6, 2 * HEIGHT), "the wrapped word starts at the left of the next line")
	runner.assert_true(Vector2i(wrapped.position) + wrapped.anchor == ORIGIN and wrapped.use_parent_material, "the block places its top left at the origin and draws through the stage shader")
	exact.free()
	wrapped.free()

func _test_explicit_breaks(runner: Node) -> void:
	var returns = _block("A\rA\nA\r\nA", WIDE)
	runner.assert_true(_widths(returns) == [3, 3, 3, 3], "0d breaks, 0a breaks, and 0a after 0d adds no second break")
	var doubled = _block("A\r\rA", WIDE)
	runner.assert_true(_widths(doubled) == [3, 0, 3], "two returns leave an empty line")
	returns.free()
	doubled.free()

func _test_tabs(runner: Node) -> void:
	var block = _block("A\tA\t\tA", WIDE)
	var expected = [Vector2i(0, 0), Vector2i(40, 0), Vector2i(120, 0)]
	runner.assert_true(_points(block) == expected and _widths(block) == [123], "tabs move to the next 40 pixel stop")
	var wrapped = _block("A\tAA", 41)
	runner.assert_true(_widths(wrapped) == [3, 6], "a word after a tab wraps when it passes the width")
	block.free()
	wrapped.free()

func _test_centering(runner: Node) -> void:
	var block = _block("AA\rA", 20, true)
	runner.assert_true(block.line_rect(0).position.x == ORIGIN.x + 7 and block.line_rect(1).position.x == ORIGIN.x + 8, "centered lines start at half the unused width")
	runner.assert_true(_points(block) == [Vector2i(7, 0), Vector2i(10, 0), Vector2i(8, HEIGHT)], "glyphs follow the centered offset")
	var runs: Array[TlcTextBlock.Run] = [TlcTextBlock.text_run("A\r", INK, false, true), TlcTextBlock.text_run("A", INK)]
	var mixed = TlcTextBlock.create(EngineTextTests.synthetic_font(), runs, 21, ORIGIN, 0)
	runner.assert_true(mixed.line_rect(0).position.x == ORIGIN.x + 9 and mixed.line_rect(1).position.x == ORIGIN.x, "centering is chosen line by line")
	block.free()
	mixed.free()

func _ink_at(block: TlcTextBlock, point: Vector2i) -> int:
	var pixel = block.image.get_pixelv(point + block.anchor)
	return int(round(pixel.r * 255.0)) if pixel.a > 0.5 else -1

func _test_inks_and_underline(runner: Node) -> void:
	var runs: Array[TlcTextBlock.Run] = [TlcTextBlock.text_run("A ", INK), TlcTextBlock.text_run("A A", OTHER_INK, true)]
	var block = TlcTextBlock.create(EngineTextTests.synthetic_font(), runs, WIDE, ORIGIN, 0)
	runner.assert_true(block.line_count() == 1 and _ink_at(block, Vector2i(0, 0)) == INK and _ink_at(block, Vector2i(6, 0)) == OTHER_INK, "two inks share one line")
	var columns: Array = []
	for column in block.image.get_width():
		if _ink_at(block, Vector2i(column - block.anchor.x, HEIGHT - 1)) == OTHER_INK and _ink_at(block, Vector2i(column - block.anchor.x, HEIGHT)) == OTHER_INK:
			columns.append(column - block.anchor.x)
	runner.assert_true(columns == [6, 7, 8, 12, 13, 14], "underline is 2 rows from line advance - 1, one advance wide, under glyphs and not spaces")
	block.free()

func _underlined(text: String, underline_rows: int, hide_underscore: bool, is_underlined: bool = true) -> TlcTextBlock:
	var runs: Array[TlcTextBlock.Run] = [TlcTextBlock.text_run(text, INK, is_underlined)]
	return TlcTextBlock.create(EngineTextTests.synthetic_font(), runs, WIDE, ORIGIN, 0, -1, underline_rows, hide_underscore)

func _test_underline_style(runner: Node) -> void:
	var thin = _underlined("A_A", 1, true)
	var expected = [Vector2i(0, 0)]
	expected.append(Vector2i(2 * ADVANCE, 0))
	for column in 3 * ADVANCE:
		expected.append(Vector2i(column, HEIGHT - 1))
	runner.assert_true(_points(thin) == expected, "a height 1 underline is the bottom row of the line, one advance wide, also under a hidden underscore")
	runner.assert_true(thin.text_size() == Vector2i(3 * ADVANCE, HEIGHT) and thin.image.get_height() == HEIGHT, "a height 1 underline stays inside the line and a hidden underscore advances")
	var shown = _underlined("A_A", 1, false)
	runner.assert_true(_points(shown).has(Vector2i(ADVANCE, 0)), "an underlined underscore is drawn by default")
	var plain = _underlined("A_A", 1, true, false)
	runner.assert_true(_points(plain).has(Vector2i(ADVANCE, 0)), "an underscore outside an underline is drawn")
	var default = _block("A_A", WIDE)
	var explicit = _underlined("A_A", TlcTextBlock.DEFAULT_UNDERLINE_HEIGHT, false, false)
	runner.assert_true(TlcTextBlock.DEFAULT_UNDERLINE_HEIGHT == 2 and default.underline_height == 2 and not default.hides_underlined_underscore and default.image.get_data() == explicit.image.get_data(), "the defaults are 2 rows and a drawn underscore")
	for block in [thin, shown, plain, default, explicit]:
		block.free()

func _test_long_word(runner: Node) -> void:
	var first = _block("AAAAAA A", 9)
	runner.assert_true(_widths(first) == [18, 3], "a word longer than the width is not split")
	var later = _block("A AAAAAA", 9)
	runner.assert_true(_widths(later) == [3, 18], "a long word wraps onto its own line")
	first.free()
	later.free()

func _test_end_pen_and_advance(runner: Node) -> void:
	var block = _block("AA AA AAA", 5 * ADVANCE)
	runner.assert_true(block.end_pen() == ORIGIN + Vector2i(9, HEIGHT + ASCENT), "the end pen sits after the last glyph on the last baseline")
	block.free()
	var runs: Array[TlcTextBlock.Run] = [TlcTextBlock.text_run("A\rA", INK)]
	var tight = TlcTextBlock.create(EngineTextTests.synthetic_font(), runs, WIDE, ORIGIN, 1, 2)
	runner.assert_true(tight.line_advance() == HEIGHT - 1 and tight.end_pen() == ORIGIN + Vector2i(3, HEIGHT - 1 + 2), "the line adjustment and baseline offset are parameters")
	runner.assert_true(TlcTextBlock.DEFAULT_LINE_ADJUSTMENT == 4, "the default line adjustment is 4")
	tight.free()
