class_name RrkTextFace
extends TlcTextProvider

const OPAQUE = 255
const UNDERLINE_DIVISOR = 14

var pixel_size = 0
var font_file: FontFile = null
var _server: TextServer = null
var _rid: RID
var _ascent = 0
var _descent = 0
var _glyphs: Dictionary = {}
var _advances: Dictionary = {}
var _rendered: Dictionary = {}

class Glyph extends RefCounted:
	var offset = Vector2i.ZERO
	var size = Vector2i.ZERO
	var coverage = PackedByteArray()

static func create(source: FontFile, size_in_pixels: int) -> RrkTextFace:
	if source == null or size_in_pixels <= 0:
		return null
	var face = RrkTextFace.new()
	face.font_file = source
	face.pixel_size = size_in_pixels
	face._server = TextServerManager.get_primary_interface()
	face._rid = source.get_rids()[0]
	face._ascent = int(ceil(source.get_ascent(size_in_pixels)))
	face._descent = int(ceil(source.get_descent(size_in_pixels)))
	return face

func line_height() -> int:
	return _ascent + _descent

func ascent() -> int:
	return _ascent

func descent() -> int:
	return _descent

func underline_thickness() -> int:
	return maxi(1, pixel_size / UNDERLINE_DIVISOR)

func underline_top() -> int:
	return maxi(1, _descent / 3)

func advance(code: int) -> int:
	if not _advances.has(code):
		var index = _server.font_get_glyph_index(_rid, pixel_size, code, 0)
		_advances[code] = roundi(_server.font_get_glyph_advance(_rid, pixel_size, index).x)
	return _advances[code]

func measure(text: String) -> int:
	var width = 0
	for code in TlcBitmapFont.character_codes(text):
		width += advance(code)
	return width

func glyph(code: int) -> Glyph:
	if _glyphs.has(code):
		return _glyphs[code]
	var created = Glyph.new()
	var size = Vector2i(pixel_size, 0)
	var index = _server.font_get_glyph_index(_rid, pixel_size, code, 0)
	if index != 0 and code > 32:
		_server.font_render_glyph(_rid, size, index)
		var uv_rect = Rect2i(_server.font_get_glyph_uv_rect(_rid, size, index))
		var atlas = _server.font_get_texture_image(_rid, size, _server.font_get_glyph_texture_idx(_rid, size, index))
		if atlas != null and uv_rect.size.x > 0 and uv_rect.size.y > 0 and atlas.get_format() == Image.FORMAT_LA8:
			created.size = uv_rect.size
			created.offset = Vector2i(_server.font_get_glyph_offset(_rid, size, index))
			created.coverage = _coverage(atlas, uv_rect)
	_glyphs[code] = created
	return created

func block(runs: Array[TlcTextBlock.Run], width: int, point: Vector2i, line_adjustment: int, baseline: int) -> TlcTextBlock:
	return RrkTextBlock.make(self, runs, width, point, line_adjustment, baseline)

func rendered_text(text: String, ink: int, underline: bool) -> TlcRenderedText:
	var cache_key = [text, ink, underline]
	if not _rendered.has(cache_key):
		_rendered[cache_key] = _render(text, ink, underline)
	return _rendered[cache_key]

func paint(bounds: Rect2i, glyph_placements: Array, underline_rects: Array) -> Image:
	var pixels = PackedByteArray()
	pixels.resize(bounds.size.x * bounds.size.y * 2)
	for placed in glyph_placements:
		_stamp(pixels, bounds, glyph(placed[0]), placed[1], placed[2])
	for underlined in underline_rects:
		var underline_rect: Rect2i = underlined[0]
		for row in underline_rect.size.y:
			for column in underline_rect.size.x:
				var target = Vector2i(underline_rect.position.x + column - bounds.position.x, underline_rect.position.y + row - bounds.position.y)
				_write(pixels, bounds.size.x, target, underlined[1], OPAQUE)
	return Image.create_from_data(bounds.size.x, bounds.size.y, false, Image.FORMAT_LA8, pixels)

func glyph_rect(code: int, pen: Vector2i) -> Rect2i:
	var found = glyph(code)
	return Rect2i(pen + found.offset, found.size)

func _render(text: String, ink: int, underline: bool) -> TlcRenderedText:
	var placements: Array = []
	var underline_rects: Array = []
	var bounds = Rect2i(0, -_ascent, 1, line_height())
	var pen_x = 0
	for code in TlcBitmapFont.character_codes(text):
		var pen = Vector2i(pen_x, 0)
		if glyph(code).size != Vector2i.ZERO:
			placements.append([code, pen, ink])
			bounds = bounds.merge(glyph_rect(code, pen))
		pen_x += advance(code)
		if underline and advance(code) > 0:
			var underline_rect = Rect2i(pen.x, underline_top(), advance(code), underline_thickness())
			underline_rects.append([underline_rect, ink])
			bounds = bounds.merge(underline_rect)
	var rendered = TlcRenderedText.new()
	rendered.text = text
	rendered.measured_width = pen_x
	rendered.anchor = -bounds.position
	rendered.image = paint(bounds, placements, underline_rects)
	rendered.texture = ImageTexture.create_from_image(rendered.image)
	return rendered

func _stamp(pixels: PackedByteArray, bounds: Rect2i, stamped: Glyph, pen: Vector2i, ink: int) -> void:
	for row in stamped.size.y:
		for column in stamped.size.x:
			var alpha = stamped.coverage[row * stamped.size.x + column]
			if alpha == 0:
				continue
			var target = pen + stamped.offset + Vector2i(column, row) - bounds.position
			_write(pixels, bounds.size.x, target, ink, alpha)

func _write(pixels: PackedByteArray, width: int, target: Vector2i, ink: int, alpha: int) -> void:
	var offset = (target.y * width + target.x) * 2
	if pixels[offset + 1] <= alpha:
		pixels[offset] = ink
		pixels[offset + 1] = alpha

func _coverage(atlas: Image, uv_rect: Rect2i) -> PackedByteArray:
	var data = atlas.get_data()
	var atlas_width = atlas.get_width()
	var result = PackedByteArray()
	result.resize(uv_rect.size.x * uv_rect.size.y)
	for row in uv_rect.size.y:
		for column in uv_rect.size.x:
			result[row * uv_rect.size.x + column] = data[((uv_rect.position.y + row) * atlas_width + uv_rect.position.x + column) * 2 + 1]
	return result
