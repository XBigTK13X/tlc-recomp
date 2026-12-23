extends RefCounted

const PAPER = 10
const BORDER = 255
const PAINT = 215
const SECOND_PAINT = 216
const OUTLINE = [
	"..........",
	".######...",
	".#....#...",
	".#.##.#...",
	".#.#..#...",
	".#.####...",
	".#....#...",
	".######...",
	"..........",
]
const LEAKING_OUTLINE = [
	"..........",
	".######...",
	".#....#...",
	".#........",
	".#....#...",
	".######...",
	"..........",
]
const SPIRAL = [
	".......",
	"######.",
	".....#.",
	".###.#.",
	".#...#.",
	".#####.",
	".......",
]

func run(runner: Node) -> void:
	_test_fill_stays_inside_the_outline(runner)
	_test_leaking_outline_fills_the_page(runner)
	_test_winding_region(runner)
	_test_refused_fills(runner)
	_test_transparent_pixels(runner)
	_test_serialize_and_restore(runner)
	_test_sheet_cel(runner)
	_test_strokes(runner)
	_test_clipped_and_recolored_stamps(runner)
	_test_spread(runner)
	_test_spread_retries(runner)
	_test_save_after_painting(runner)
	_time_full_spread(runner)

func _picture(rows: Array) -> Image:
	var pixels = PackedByteArray()
	for row in rows:
		for column in row.length():
			var is_line = row[column] == "#"
			pixels.append(BORDER if is_line else PAPER)
			pixels.append(0 if is_line else 255)
	return Image.create_from_data(rows[0].length(), rows.size(), false, Image.FORMAT_LA8, pixels)

func _canvas(rows: Array) -> TlcIndexedCanvas:
	var canvas = TlcIndexedCanvas.new()
	var image = _picture(rows)
	canvas.load_from_image(image, Rect2i(Vector2i.ZERO, image.get_size()))
	return canvas

func _count(canvas: TlcIndexedCanvas, index: int) -> int:
	var found = 0
	for row in canvas.canvas_size.y:
		for column in canvas.canvas_size.x:
			if canvas.sample(Vector2i(column, row)) == index:
				found += 1
	return found

func _open_count(rows: Array) -> int:
	var found = 0
	for row in rows:
		found += row.count(".")
	return found

func _test_fill_stays_inside_the_outline(runner: Node) -> void:
	var canvas = _canvas(OUTLINE)
	runner.assert_true(canvas.use_parent_material and not canvas.centered, "canvas draws from its corner through the parent palette material")
	runner.assert_true(canvas.fill(Vector2i(2, 2), PAINT, BORDER), "filling inside an outline changes pixels")
	runner.assert_true(canvas.sample(Vector2i(4, 4)) == PAINT, "the fill follows the winding inside of the outline")
	runner.assert_true(canvas.sample(Vector2i(0, 0)) == PAPER and canvas.sample(Vector2i(8, 4)) == PAPER, "pixels outside the outline keep the paper index")
	runner.assert_true(canvas.sample(Vector2i(1, 1)) == BORDER, "line pixels keep the border index")
	runner.assert_true(canvas.last_fill_contains(Vector2i(4, 4)) and not canvas.last_fill_contains(Vector2i(0, 0)), "the last filled region is known")
	runner.assert_true(canvas.fill(Vector2i(4, 4), SECOND_PAINT, BORDER) and _count(canvas, PAINT) == 0, "a second color replaces the first in the same region")
	runner.assert_true(not canvas.fill(Vector2i(2, 2), SECOND_PAINT, BORDER), "filling with the present color changes nothing")
	runner.assert_true(canvas.last_fill_contains(Vector2i(4, 4)), "an unchanged fill still reports its region")
	canvas.free()

func _test_leaking_outline_fills_the_page(runner: Node) -> void:
	var canvas = _canvas(LEAKING_OUTLINE)
	canvas.fill(Vector2i(2, 2), PAINT, BORDER)
	runner.assert_true(_count(canvas, PAINT) == _open_count(LEAKING_OUTLINE), "a leaking outline fills every open pixel of the page")
	canvas.free()

func _test_winding_region(runner: Node) -> void:
	var canvas = _canvas(SPIRAL)
	canvas.fill(Vector2i(2, 4), PAINT, BORDER)
	runner.assert_true(_count(canvas, PAINT) == _open_count(SPIRAL), "the fill turns through a spiral in every direction")
	canvas.free()

func _test_refused_fills(runner: Node) -> void:
	var canvas = _canvas(OUTLINE)
	var before = canvas.serialize()
	runner.assert_true(not canvas.fill(Vector2i(1, 1), PAINT, BORDER), "a click on a border pixel does nothing")
	runner.assert_true(not canvas.fill(Vector2i(-1, 2), PAINT, BORDER) and not canvas.fill(Vector2i(10, 2), PAINT, BORDER), "a click outside the picture does nothing")
	runner.assert_true(not canvas.fill(Vector2i(2, 2), BORDER, BORDER), "the border index is never painted")
	runner.assert_true(canvas.serialize() == before, "refused fills leave the picture unchanged")
	runner.assert_true(not canvas.last_fill_contains(Vector2i(2, 2)), "a refused fill has an empty region")
	runner.assert_true(canvas.sample(Vector2i(10, 0)) == TlcIndexedCanvas.NO_SAMPLE, "sampling outside the picture reports no index")
	canvas.free()

func _test_transparent_pixels(runner: Node) -> void:
	var pixels = PackedByteArray([PAPER, 255, PAPER, 0, PAPER, 255])
	var canvas = TlcIndexedCanvas.new()
	canvas.load_from_image(Image.create_from_data(3, 1, false, Image.FORMAT_LA8, pixels), Rect2i(0, 0, 3, 1))
	runner.assert_true(not canvas.fill(Vector2i(1, 0), PAINT, BORDER), "a transparent pixel is never filled")
	canvas.fill(Vector2i(0, 0), PAINT, BORDER)
	runner.assert_true(canvas.sample(Vector2i(1, 0)) == PAPER and canvas.sample(Vector2i(2, 0)) == PAPER, "a fill does not cross transparent pixels")
	canvas.free()

func _test_serialize_and_restore(runner: Node) -> void:
	var canvas = _canvas(OUTLINE)
	var clean = canvas.serialize()
	canvas.fill(Vector2i(2, 2), PAINT, BORDER)
	var painted = canvas.serialize()
	runner.assert_true(canvas.restore(clean) and canvas.serialize() == clean, "restoring the clean copy is byte identical")
	runner.assert_true(canvas.sample(Vector2i(2, 2)) == PAPER, "the restored picture has no paint")
	var other = TlcIndexedCanvas.new()
	runner.assert_true(other.restore(painted) and other.serialize() == painted, "restore after serialize is byte identical on a new canvas")
	runner.assert_true(other.canvas_size == canvas.canvas_size and other.sample(Vector2i(2, 2)) == PAINT, "the restored canvas keeps its size and paint")
	runner.assert_true(not other.restore(PackedByteArray()) and not other.restore(painted.slice(0, painted.size() - 1)), "bytes of the wrong length are rejected")
	runner.assert_true(other.serialize() == painted, "rejected bytes leave the picture unchanged")
	other.free()
	canvas.free()

func _test_sheet_cel(runner: Node) -> void:
	var atlas = _picture(OUTLINE)
	var regions: Array[Rect2i] = [Rect2i(1, 1, 6, 7)]
	var sheet = TlcAnimationSheet.create("TEST:1", [], regions, ImageTexture.create_from_image(atlas))
	var canvas = TlcIndexedCanvas.new()
	runner.assert_true(canvas.load_from_sheet_cel(sheet, 0) and canvas.canvas_size == Vector2i(6, 7), "a sheet cel loads at its own size")
	runner.assert_true(canvas.sample(Vector2i(0, 0)) == BORDER and canvas.sample(Vector2i(1, 1)) == PAPER, "the cel pixels keep their indices")
	canvas.fill(Vector2i(1, 1), PAINT, BORDER)
	runner.assert_true(sheet.atlas_texture.get_image().get_data() == atlas.get_data(), "painting leaves the sheet atlas untouched")
	runner.assert_true(not canvas.load_from_sheet_cel(sheet, 1), "a missing cel is rejected")
	canvas.free()

func _blank(width: int, height: int) -> TlcIndexedCanvas:
	var canvas = TlcIndexedCanvas.new()
	canvas.load_blank(Vector2i(width, height), PAPER)
	return canvas

func _brush(side: int, index: int) -> Image:
	var pixels = PackedByteArray()
	for ii in side * side:
		pixels.append_array(PackedByteArray([index, 255]))
	return Image.create_from_data(side, side, false, Image.FORMAT_LA8, pixels)

func _always() -> bool:
	return true

func _test_strokes(runner: Node) -> void:
	var canvas = _blank(21, 21)
	runner.assert_true(canvas.canvas_size == Vector2i(21, 21) and _count(canvas, PAPER) == 441, "a blank canvas holds one index")
	var clean = canvas.serialize()
	var center = Vector2i(10, 10)
	var ends: Array[Vector2i] = [Vector2i(8, 0), Vector2i(8, 8), Vector2i(0, 8), Vector2i(-8, 8), Vector2i(-8, 0), Vector2i(-8, -8), Vector2i(0, -8), Vector2i(8, -8), Vector2i(8, 3), Vector2i(-3, -8)]
	for delta in ends:
		canvas.restore(clean)
		canvas.stroke(_brush(1, PAINT), center, center + delta)
		var length = maxi(absi(delta.x), absi(delta.y))
		var joined = canvas.sample(center) == PAINT and canvas.sample(center + delta) == PAINT
		runner.assert_true(joined and _count(canvas, PAINT) == length + 1, "a stroke toward %s joins its ends one pixel per step" % delta)
	canvas.restore(clean)
	canvas.stroke(_brush(3, PAINT), center, center)
	runner.assert_true(_count(canvas, PAINT) == 9 and canvas.sample(Vector2i(9, 9)) == PAINT, "a brush is centered on the point")
	runner.assert_true(not canvas.stroke(_brush(3, PAINT), center, center), "painting the same pixels again changes nothing")
	canvas.free()

func _test_clipped_and_recolored_stamps(runner: Node) -> void:
	var canvas = _blank(6, 5)
	var brush = _brush(4, PAINT)
	runner.assert_true(canvas.stamp(brush, Vector2i(-2, -2)) and _count(canvas, PAINT) == 4, "a stamp is clipped at the near corner")
	runner.assert_true(canvas.stamp(brush, Vector2i(5, 3)) and _count(canvas, PAINT) == 6, "a stamp is clipped at the far corner")
	runner.assert_true(not canvas.stamp(brush, Vector2i(6, 0)) and not canvas.stamp(brush, Vector2i(-4, 0)), "a stamp outside the canvas changes nothing")
	var pixels = PackedByteArray([PAINT, 255, BORDER, 0, SECOND_PAINT, 255])
	var picture = Image.create_from_data(3, 1, false, Image.FORMAT_LA8, pixels)
	var recolored = TlcIndexedCanvas.recolored(picture, PAINT, 100)
	canvas.stamp(recolored, Vector2i(0, 2))
	runner.assert_true(canvas.sample(Vector2i(0, 2)) == 100 and canvas.sample(Vector2i(2, 2)) == SECOND_PAINT, "only the replaced index changes color")
	runner.assert_true(canvas.sample(Vector2i(1, 2)) == PAPER and picture.get_data() == pixels, "transparent pixels and the source picture are left alone")
	canvas.free()

func _test_spread(runner: Node) -> void:
	var canvas = _canvas(OUTLINE)
	runner.assert_true(canvas.start_spread(Vector2i(2, 2), PAINT) and canvas.sample(Vector2i(2, 2)) == PAINT, "a spread colors its start at once")
	runner.assert_true(canvas.spread(_always) and canvas.sample(Vector2i(3, 2)) == PAINT and canvas.sample(Vector2i(4, 2)) == PAPER, "one step reaches only the neighbors")
	var steps = 0
	while canvas.spread(_always, 2):
		steps += 1
	runner.assert_true(not canvas.is_spreading() and steps < 20, "the spread ends")
	runner.assert_true(canvas.sample(Vector2i(4, 4)) == PAINT and canvas.sample(Vector2i(0, 0)) == PAPER and canvas.sample(Vector2i(1, 1)) == BORDER, "the spread stays inside its start color")
	runner.assert_true(not canvas.start_spread(Vector2i(-1, 0), PAINT) and not canvas.spread(_always), "a spread from outside does nothing")
	canvas.start_spread(Vector2i(0, 0), PAINT)
	runner.assert_true(not canvas.spread(func() -> bool: return false), "a step that takes nothing ends the spread")
	canvas.free()

func _test_spread_retries(runner: Node) -> void:
	var canvas = _blank(3, 1)
	var picks = [false, true, true]
	canvas.start_spread(Vector2i(1, 0), PAINT)
	canvas.spread(func() -> bool: return picks.pop_front())
	runner.assert_true(canvas.sample(Vector2i(0, 0)) == PAPER and canvas.sample(Vector2i(2, 0)) == PAINT, "the caller decides which neighbor takes color")
	canvas.spread(func() -> bool: return picks.pop_front())
	runner.assert_true(canvas.sample(Vector2i(0, 0)) == PAINT and picks.is_empty(), "a passed-over neighbor gets another chance at the next step")
	canvas.free()

func _test_save_after_painting(runner: Node) -> void:
	var canvas = _blank(12, 9)
	canvas.stroke(_brush(2, PAINT), Vector2i(1, 1), Vector2i(10, 7))
	canvas.start_spread(Vector2i(11, 0), SECOND_PAINT)
	canvas.spread(_always)
	var saved = canvas.serialize()
	var other = TlcIndexedCanvas.new()
	runner.assert_true(other.restore(saved) and other.serialize() == saved, "a painting is saved and restored byte for byte")
	runner.assert_true(canvas.restore(saved) and not canvas.is_spreading(), "restoring ends a spread")
	other.free()
	canvas.free()

func _time_full_spread(runner: Node) -> void:
	var canvas = _blank(249, 185)
	canvas.start_spread(Vector2i(124, 92), PAINT)
	var longest = 0
	var spreading = true
	while spreading:
		var began = Time.get_ticks_usec()
		spreading = canvas.spread(_always)
		longest = maxi(longest, Time.get_ticks_usec() - began)
	print("longest 249x185 spread step: %.2f ms" % (longest / 1000.0))
	runner.assert_true(_count(canvas, PAINT) == 249 * 185, "a spread fills the whole painting")
	canvas.free()
