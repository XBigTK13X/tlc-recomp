extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const SAMPLE_TEXT = "Reader Rabbit"
const INK = 7
const GLYPH_WIDTH = 2
const GLYPH_ADVANCE = 3
const KERN = -1
const ASCENT = 3
const DESCENT = 1

func run(runner: Node) -> void:
	_test_layout(runner)
	_test_missing_glyph(runner)
	_test_centered(runner)
	_test_underline(runner)
	_test_newline_and_measure(runner)
	_test_cache(runner)
	_test_retail_fonts(runner)

static func synthetic_font() -> TlcBitmapFont:
	var glyphs: Array = []
	for code in 256:
		var missing = code == 66
		var width = 0 if code == 32 else GLYPH_WIDTH
		glyphs.append({"code": code, "atlas_x": code * GLYPH_WIDTH, "width": width, "left_offset": 1, "advance": 0 if missing else GLYPH_ADVANCE, "missing": missing})
	glyphs[254].advance = 5
	var atlas = Image.create_empty(256 * GLYPH_WIDTH, ASCENT + DESCENT, false, Image.FORMAT_L8)
	for code in 256:
		atlas.set_pixel(code * GLYPH_WIDTH, 0, Color(1, 1, 1))
	var metrics = {"first_char": 0, "last_char": 255, "fallback_code": 254, "kern_max": KERN, "ascent": ASCENT, "descent": DESCENT, "rect_height": ASCENT + DESCENT}
	return TlcBitmapFont.from_pack_data("TEST:1", {"metrics": metrics, "glyphs": glyphs}, atlas)

static func ink_points(image: Image, origin: Vector2i) -> Array:
	var points: Array = []
	for row in image.get_height():
		for column in image.get_width():
			var pixel = image.get_pixel(column, row)
			if pixel.a > 0.5 and pixel.r > 0.0:
				points.append(Vector2i(column, row) - origin)
	return points

func _test_layout(runner: Node) -> void:
	var font = synthetic_font()
	var label = TlcTextLabel.create(font, "AA", INK, Vector2i(100, 50))
	var points = ink_points(label.rendered.image, label.rendered.anchor)
	runner.assert_true(points == [Vector2i(0, -ASCENT), Vector2i(3, -ASCENT)], "glyphs draw at pen + kern_max + left offset with their top at baseline - ascent")
	runner.assert_true(Vector2i(label.position) + label.rendered.anchor == Vector2i(100, 50), "the label places its anchor at the given x and baseline")
	var pixel = label.rendered.image.get_pixel(label.rendered.anchor.x, label.rendered.anchor.y - ASCENT)
	runner.assert_true(label.rendered.image.get_format() == Image.FORMAT_LA8 and int(round(pixel.r * 255.0)) == INK, "text renders into LA8 with L holding the ink palette index")
	runner.assert_true(label.use_parent_material and label.measure("AA") == 2 * GLYPH_ADVANCE, "label draws through the stage palette shader and measures by advances")
	label.free()

func _test_missing_glyph(runner: Node) -> void:
	var font = synthetic_font()
	runner.assert_true(font.measure("B") == 5 and font.glyph_for(66).code == 254, "a missing glyph is drawn and measured as glyph last_char - 1")
	runner.assert_true(font.measure(" ") == GLYPH_ADVANCE and ink_points(font.rendered_text(" ", INK, false).image, Vector2i.ZERO).is_empty(), "a zero width glyph draws nothing but advances")

func _test_centered(runner: Node) -> void:
	var font = synthetic_font()
	var label = TlcTextLabel.create(font, "AAA", INK, Vector2i(100, 50), TlcTextLabel.Alignment.CENTER)
	runner.assert_true(label.draw_origin() == Vector2i(100 - 9 / 2, 50 + (ASCENT - DESCENT) / 2), "centered text subtracts half the width and adds (ascent - descent) / 2")
	runner.assert_true(Vector2i(label.position) + label.rendered.anchor == label.draw_origin(), "centered text reuses the left-aligned image")
	label.free()

func _test_underline(runner: Node) -> void:
	var font = synthetic_font()
	var rendered = font.rendered_text("A A", INK, true)
	var points = ink_points(rendered.image, rendered.anchor)
	var underline_row: Array = []
	for point in points:
		if point.y == ASCENT + 1:
			underline_row.append(point.x)
	runner.assert_true(underline_row == [0, 1, 2, 3, 6, 7, 8, 9], "underline runs advance + 1 pixels at baseline + ascent + 1 under each drawn glyph")

func _test_newline_and_measure(runner: Node) -> void:
	var font = synthetic_font()
	var rendered = font.rendered_text("A\nA", INK, false)
	var points = ink_points(rendered.image, rendered.anchor)
	runner.assert_true(points == [Vector2i(0, -ASCENT), Vector2i(0, -ASCENT + ASCENT + DESCENT)], "a newline returns the pen to the start x and moves down rect_height")
	runner.assert_true(font.measure("A\nA") == 2 * GLYPH_ADVANCE + TlcBitmapFont.NEWLINE_MEASURE, "measure counts a newline as 1000 like retail")

func _test_cache(runner: Node) -> void:
	var font = synthetic_font()
	var first = font.rendered_text("AB", INK, false)
	var again = font.rendered_text("AB", INK, false)
	var other_ink = font.rendered_text("AB", INK + 1, false)
	var underlined = font.rendered_text("AB", INK, true)
	runner.assert_true(first == again and first != other_ink and first != underlined and font.cached_text_count() == 3, "renders are cached by text, ink, and underline")

func _test_retail_fonts(runner: Node) -> void:
	var pack = EngineTestSupport.retail_pack()
	if pack == null:
		return
	var directory = EngineTestSupport.catalog_directory().path_join(pack.game_id()).path_join("fonts") + "/"
	if EngineTestSupport.catalog_directory() == "" or not DirAccess.dir_exists_absolute(directory):
		print("SKIP: no pipeline font renders at " + directory)
		pack.close()
		return
	for font_key in Rr1Assets.ALL_FONTS:
		var font = pack.font(font_key)
		var reference = Image.load_from_file(directory + "reader_rabbit_" + font_key.replace(":", "_") + ".png")
		var rendered = font.rendered_text(SAMPLE_TEXT, INK, false)
		var left_pad = maxi(0, -font.kern_max())
		runner.assert_true(font.measure(SAMPLE_TEXT) + left_pad == reference.get_width(), font_key + " width matches the pipeline render (" + str(reference.get_width()) + ")")
		var reference_points = ink_points(reference, Vector2i(left_pad, font.ascent()))
		var engine_points: Array = []
		for point in ink_points(rendered.image, rendered.anchor):
			if point.x + left_pad < reference.get_width():
				engine_points.append(point)
		reference_points.sort()
		engine_points.sort()
		runner.assert_true(engine_points == reference_points and not engine_points.is_empty(), font_key + " ink pixels match the pipeline render (" + str(reference_points.size()) + ")")
	pack.close()
