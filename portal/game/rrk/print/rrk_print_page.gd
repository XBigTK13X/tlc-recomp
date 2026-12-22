class_name RrkPrintPage
extends RefCounted

const CHANNELS = 3
const SOURCE_CHANNELS = 2
const WHITE = 255
const BLACK = 0
const TEXT_INK = 1

static func page_size(rect: Rect2i) -> Vector2i:
	return Vector2i(rect.size.x, rect.size.y + 2 * RrkAssets.PRINT_MARGIN)

static func compose(pack: TlcPack, face: RrkTextFace, palette_key: String, background_key: String, rect: Rect2i, sprites: Array, title: String, subtitle: String) -> Image:
	var size = page_size(rect)
	var palette = pack.palette_bytes(palette_key)
	var page = PackedByteArray()
	page.resize(size.x * size.y * CHANNELS)
	page.fill(WHITE)
	var clip = Rect2i(Vector2i(0, RrkAssets.PRINT_MARGIN), rect.size)
	var offset = clip.position - rect.position
	var backdrop = pack.background_image(background_key)
	if backdrop != null:
		_stamp_indexed(page, size, palette, backdrop, rect, clip.position, clip)
	for sprite in sprites:
		_stamp_sprite(page, size, palette, sprite, offset, clip)
	_stamp_line(page, size, face, title, RrkAssets.PRINT_MARGIN / 2)
	_stamp_line(page, size, face, subtitle, RrkAssets.PRINT_MARGIN + rect.size.y + RrkAssets.PRINT_MARGIN / 2)
	return Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGB8, page)

static func is_ink(page: Image, point: Vector2i) -> bool:
	return page.get_pixelv(point).r < 0.5

static func _stamp_sprite(page: PackedByteArray, size: Vector2i, palette: PackedByteArray, sprite: Node2D, offset: Vector2i, clip: Rect2i) -> void:
	if not sprite.visible:
		return
	if sprite is RrkAnimationPlayer:
		if sprite.current_cel < 0:
			return
		var point = Vector2i(sprite.position) + sprite.cel_origin
		_stamp_indexed(page, size, palette, sprite.atlas_image, sprite.cel_regions[sprite.current_cel], point + offset, clip)
	elif sprite is Sprite2D and sprite.texture != null:
		var image: Image = sprite.current_image() if sprite is TlcIndexedCanvas else sprite.texture.get_image()
		_stamp_indexed(page, size, palette, image, Rect2i(Vector2i.ZERO, image.get_size()), Vector2i(sprite.position) + offset, clip)

static func _stamp_indexed(page: PackedByteArray, size: Vector2i, palette: PackedByteArray, source: Image, region: Rect2i, point: Vector2i, clip: Rect2i) -> void:
	var pixels = source.get_data()
	var source_width = source.get_width()
	var channels = SOURCE_CHANNELS if source.get_format() == Image.FORMAT_LA8 else 1
	var target = Rect2i(point, region.size).intersection(Rect2i(Vector2i.ZERO, size)).intersection(clip)
	if palette.is_empty() or target.size.x <= 0 or target.size.y <= 0:
		return
	for row in range(target.position.y, target.end.y):
		for column in range(target.position.x, target.end.x):
			var source_offset = ((row - point.y + region.position.y) * source_width + column - point.x + region.position.x) * channels
			if channels == SOURCE_CHANNELS and pixels[source_offset + 1] == 0:
				continue
			var palette_offset = pixels[source_offset] * 3
			var page_offset = (row * size.x + column) * CHANNELS
			page[page_offset] = palette[palette_offset]
			page[page_offset + 1] = palette[palette_offset + 1]
			page[page_offset + 2] = palette[palette_offset + 2]

static func _stamp_line(page: PackedByteArray, size: Vector2i, face: RrkTextFace, text: String, middle: int) -> void:
	if text == "" or face == null:
		return
	var rendered = face.rendered_text(text, TEXT_INK, false)
	var baseline = middle + (face.ascent() - face.descent()) / 2
	var point = Vector2i(size.x / 2 - rendered.measured_width / 2, baseline) - rendered.anchor
	var pixels = rendered.image.get_data()
	var width = rendered.image.get_width()
	var target = Rect2i(point, rendered.size()).intersection(Rect2i(Vector2i.ZERO, size))
	for row in range(target.position.y, target.end.y):
		for column in range(target.position.x, target.end.x):
			if pixels[((row - point.y) * width + column - point.x) * SOURCE_CHANNELS + 1] != 0:
				var page_offset = (row * size.x + column) * CHANNELS
				page[page_offset] = BLACK
				page[page_offset + 1] = BLACK
				page[page_offset + 2] = BLACK
