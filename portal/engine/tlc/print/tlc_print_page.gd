class_name TlcPrintPage
extends RefCounted

const CHANNELS = 3
const SOURCE_CHANNELS = 2
const WHITE = 255
const BLACK = 0
const TEXT_INK = 1

var size = Vector2i.ZERO
var palette = PackedByteArray()
var clip = Rect2i()
var _pixels = PackedByteArray()

static func create(page_size_value: Vector2i, page_palette: PackedByteArray) -> TlcPrintPage:
	var page = TlcPrintPage.new()
	page.size = page_size_value
	page.palette = page_palette
	page.clip = Rect2i(Vector2i.ZERO, page_size_value)
	page._pixels.resize(page_size_value.x * page_size_value.y * CHANNELS)
	page._pixels.fill(WHITE)
	return page

static func capture_stage(stage: TlcStage, stage_palette: PackedByteArray) -> Image:
	var page = TlcPrintPage.create(stage.native_size, stage_palette)
	var drawn: Array = []
	for child in stage.get_children():
		_collect_sprites(child, Vector2.ZERO, 0, drawn)
	drawn.sort_custom(func(first, second): return first.depth < second.depth or (first.depth == second.depth and first.order < second.order))
	var images: Dictionary = {}
	for entry in drawn:
		var sprite: Sprite2D = entry.sprite
		if not images.has(sprite.texture):
			images[sprite.texture] = sprite.texture.get_image()
		var image: Image = images[sprite.texture]
		var region = Rect2i(sprite.region_rect) if sprite.region_enabled else Rect2i(Vector2i.ZERO, image.get_size())
		page.stamp_indexed(image, region, Vector2i(entry.position), sprite.flip_h)
	return page.image()

static func is_ink(page_image: Image, point: Vector2i) -> bool:
	return page_image.get_pixelv(point).r < 0.5

func image() -> Image:
	return Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGB8, _pixels)

func stamp_indexed(source: Image, region: Rect2i, point: Vector2i, mirrored: bool = false) -> void:
	var target = Rect2i(point, region.size).intersection(Rect2i(Vector2i.ZERO, size)).intersection(clip)
	if palette.is_empty() or target.size.x <= 0 or target.size.y <= 0:
		return
	if source.get_format() != Image.FORMAT_LA8 and source.get_format() != Image.FORMAT_L8:
		return
	var page_pixels = _pixels
	var source_pixels = source.get_data()
	var source_width = source.get_width()
	var channels = SOURCE_CHANNELS if source.get_format() == Image.FORMAT_LA8 else 1
	for row in range(target.position.y, target.end.y):
		var source_row = (row - point.y + region.position.y) * source_width
		for column in range(target.position.x, target.end.x):
			var source_column = region.end.x - 1 - (column - point.x) if mirrored else column - point.x + region.position.x
			var source_offset = (source_row + source_column) * channels
			if channels == SOURCE_CHANNELS and source_pixels[source_offset + 1] == 0:
				continue
			var palette_offset = source_pixels[source_offset] * CHANNELS
			var page_offset = (row * size.x + column) * CHANNELS
			page_pixels[page_offset] = palette[palette_offset]
			page_pixels[page_offset + 1] = palette[palette_offset + 1]
			page_pixels[page_offset + 2] = palette[palette_offset + 2]

func stamp_line(font, text: String, middle: int) -> void:
	if text == "" or font == null:
		return
	var page_pixels = _pixels
	var rendered = font.rendered_text(text, TEXT_INK, false)
	var baseline = middle + (font.ascent() - font.descent()) / 2
	var point = Vector2i(size.x / 2 - rendered.measured_width / 2, baseline) - rendered.anchor
	var text_pixels = rendered.image.get_data()
	var width = rendered.image.get_width()
	var target = Rect2i(point, rendered.size()).intersection(Rect2i(Vector2i.ZERO, size))
	for row in range(target.position.y, target.end.y):
		for column in range(target.position.x, target.end.x):
			if text_pixels[((row - point.y) * width + column - point.x) * SOURCE_CHANNELS + 1] != 0:
				var page_offset = (row * size.x + column) * CHANNELS
				page_pixels[page_offset] = BLACK
				page_pixels[page_offset + 1] = BLACK
				page_pixels[page_offset + 2] = BLACK

static func _collect_sprites(node: Node, parent_position: Vector2, parent_depth: int, drawn: Array) -> void:
	if not node is Node2D or not node.visible:
		return
	var depth = parent_depth + node.z_index if node.z_as_relative else node.z_index
	var node_position = parent_position + node.position
	if node is Sprite2D and node.texture != null:
		drawn.append({"sprite": node, "position": node_position, "depth": depth, "order": drawn.size()})
	for child in node.get_children():
		_collect_sprites(child, node_position, depth, drawn)
