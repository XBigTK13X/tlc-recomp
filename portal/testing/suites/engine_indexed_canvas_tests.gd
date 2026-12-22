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
