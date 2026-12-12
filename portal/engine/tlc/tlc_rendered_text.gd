class_name TlcRenderedText
extends RefCounted

const OPAQUE = 255

var text = ""
var image: Image
var texture: ImageTexture
var anchor = Vector2i.ZERO
var measured_width = 0

static func render(font: TlcBitmapFont, text_value: String, ink: int, underline: bool) -> TlcRenderedText:
	var glyph_rects: Array = []
	var underline_rects: Array = []
	var glyph_height = font.ascent() + font.descent()
	var bounds = Rect2i(0, -font.ascent(), 1, font.line_height())
	var pen_x = 0
	var baseline = 0
	for code in TlcBitmapFont.character_codes(text_value):
		if code == TlcBitmapFont.NEWLINE:
			pen_x = 0
			baseline += font.line_height()
			continue
		var glyph = font.glyph_for(code)
		var glyph_width = int(glyph.width)
		var advance = int(glyph.advance)
		if glyph_width > 0:
			var glyph_rect = Rect2i(pen_x + font.kern_max() + int(glyph.left_offset), baseline - font.ascent(), glyph_width, glyph_height)
			glyph_rects.append([glyph_rect, int(glyph.atlas_x), ink])
			bounds = bounds.merge(glyph_rect)
			if underline:
				var underline_rect = Rect2i(pen_x, baseline + font.ascent() + 1, advance + 1, 1)
				underline_rects.append([underline_rect, ink])
				bounds = bounds.merge(underline_rect)
		pen_x += advance
	var rendered = TlcRenderedText.new()
	rendered.text = text_value
	rendered.measured_width = font.measure(text_value)
	rendered.anchor = -bounds.position
	rendered.image = paint(font, bounds, glyph_rects, underline_rects)
	rendered.texture = ImageTexture.create_from_image(rendered.image)
	return rendered

static func paint(font: TlcBitmapFont, bounds: Rect2i, glyph_rects: Array, underline_rects: Array) -> Image:
	var pixels = PackedByteArray()
	pixels.resize(bounds.size.x * bounds.size.y * 2)
	var atlas_pixels = font.atlas_image.get_data()
	var atlas_width = font.atlas_image.get_width()
	var atlas_height = font.atlas_image.get_height()
	for placed in glyph_rects:
		var glyph_rect: Rect2i = placed[0]
		var atlas_x: int = placed[1]
		var ink: int = placed[2]
		for row in mini(glyph_rect.size.y, atlas_height):
			var target_y = glyph_rect.position.y + row - bounds.position.y
			for column in glyph_rect.size.x:
				if atlas_pixels[row * atlas_width + atlas_x + column] == 0:
					continue
				var target_x = glyph_rect.position.x + column - bounds.position.x
				_set_ink(pixels, (target_y * bounds.size.x + target_x) * 2, ink)
	for underlined in underline_rects:
		var underline_rect: Rect2i = underlined[0]
		var ink: int = underlined[1]
		var target_y = underline_rect.position.y - bounds.position.y
		for row in underline_rect.size.y:
			for column in underline_rect.size.x:
				var target_x = underline_rect.position.x + column - bounds.position.x
				_set_ink(pixels, ((target_y + row) * bounds.size.x + target_x) * 2, ink)
	return Image.create_from_data(bounds.size.x, bounds.size.y, false, Image.FORMAT_LA8, pixels)

static func _set_ink(pixels: PackedByteArray, offset: int, ink: int) -> void:
	pixels[offset] = ink
	pixels[offset + 1] = OPAQUE

func size() -> Vector2i:
	return image.get_size()

func is_ink(image_x: int, image_y: int) -> bool:
	return image.get_pixel(image_x, image_y).a > 0.5
