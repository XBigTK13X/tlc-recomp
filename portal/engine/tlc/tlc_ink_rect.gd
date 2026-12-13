class_name TlcInkRect
extends Sprite2D

const OPAQUE = 255
const BYTES_PER_PIXEL = 2

var rect = Rect2i()
var ink = 0
var filled = true

static func create(ink_rect: Rect2i, rect_ink: int, is_filled: bool) -> TlcInkRect:
	var shape = TlcInkRect.new()
	shape.rect = ink_rect
	shape.ink = rect_ink
	shape.filled = is_filled
	shape.refresh()
	return shape

func _init() -> void:
	centered = false
	use_parent_material = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func place(ink_rect: Rect2i) -> void:
	rect = ink_rect
	refresh()

func covers(image_x: int, image_y: int) -> bool:
	if filled:
		return true
	return image_x == 0 or image_y == 0 or image_x == rect.size.x - 1 or image_y == rect.size.y - 1

func refresh() -> void:
	position = Vector2(rect.position)
	if rect.size.x <= 0 or rect.size.y <= 0:
		texture = null
		return
	var solid = filled and get_script() == TlcInkRect
	var pixels = _solid_pixels() if solid else _covered_pixels()
	texture = ImageTexture.create_from_image(Image.create_from_data(rect.size.x, rect.size.y, false, Image.FORMAT_LA8, pixels))

func _solid_pixels() -> PackedByteArray:
	var byte_count = rect.size.x * rect.size.y * BYTES_PER_PIXEL
	var pixels = PackedByteArray([ink, OPAQUE])
	while pixels.size() < byte_count:
		pixels.append_array(pixels)
	pixels.resize(byte_count)
	return pixels

func _covered_pixels() -> PackedByteArray:
	var pixels = PackedByteArray()
	pixels.resize(rect.size.x * rect.size.y * BYTES_PER_PIXEL)
	for image_y in rect.size.y:
		for image_x in rect.size.x:
			if covers(image_x, image_y):
				var offset = (image_y * rect.size.x + image_x) * BYTES_PER_PIXEL
				pixels[offset] = ink
				pixels[offset + 1] = OPAQUE
	return pixels
