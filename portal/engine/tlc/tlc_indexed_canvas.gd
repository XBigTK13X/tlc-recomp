class_name TlcIndexedCanvas
extends Sprite2D

const BYTES_PER_PIXEL = 2
const HEADER_BYTE_COUNT = 8
const HEIGHT_OFFSET = 4
const NO_SAMPLE = -1

var canvas_size = Vector2i.ZERO
var _pixels = PackedByteArray()
var _region = PackedByteArray()

func _init() -> void:
	centered = false
	use_parent_material = true

func load_from_sheet_cel(sheet: TlcAnimationSheet, cel_index: int) -> bool:
	if sheet == null or cel_index < 0 or cel_index >= sheet.cel_regions.size():
		return false
	return load_from_image(sheet.atlas_texture.get_image(), sheet.cel_regions[cel_index])

func load_from_image(atlas_image: Image, region: Rect2i) -> bool:
	if atlas_image == null or atlas_image.get_format() != Image.FORMAT_LA8:
		return false
	if not region.has_area() or not Rect2i(Vector2i.ZERO, atlas_image.get_size()).encloses(region):
		return false
	_show_pixels(region.size, atlas_image.get_region(region).get_data())
	return true

func sample(point: Vector2i) -> int:
	if not _contains(point):
		return NO_SAMPLE
	return _pixels[_offset(point) * BYTES_PER_PIXEL]

func fill(point: Vector2i, index: int, border_index: int) -> bool:
	_region.fill(0)
	if not _contains(point) or index == border_index or not _is_open(_offset(point), border_index):
		return false
	var changed = false
	var width = canvas_size.x
	var seeds = PackedInt32Array([_offset(point)])
	while not seeds.is_empty():
		var seed_offset = seeds[seeds.size() - 1]
		seeds.remove_at(seeds.size() - 1)
		if _region[seed_offset] != 0:
			continue
		var row_start = seed_offset - seed_offset % width
		var left = seed_offset
		while left > row_start and _is_open(left - 1, border_index):
			left -= 1
		var right = seed_offset
		while right < row_start + width - 1 and _is_open(right + 1, border_index):
			right += 1
		for offset in range(left, right + 1):
			_region[offset] = 1
			if _pixels[offset * BYTES_PER_PIXEL] != index:
				_pixels[offset * BYTES_PER_PIXEL] = index
				changed = true
		if row_start > 0:
			_add_seeds(seeds, left - width, right - width, border_index)
		if row_start + width < _region.size():
			_add_seeds(seeds, left + width, right + width, border_index)
	if changed:
		_update_texture()
	return changed

func last_fill_contains(point: Vector2i) -> bool:
	return _contains(point) and _region[_offset(point)] != 0

func serialize() -> PackedByteArray:
	var bytes = PackedByteArray()
	bytes.resize(HEADER_BYTE_COUNT)
	bytes.encode_u32(0, canvas_size.x)
	bytes.encode_u32(HEIGHT_OFFSET, canvas_size.y)
	bytes.append_array(_pixels)
	return bytes

func restore(bytes: PackedByteArray) -> bool:
	if bytes.size() <= HEADER_BYTE_COUNT:
		return false
	var restored_size = Vector2i(bytes.decode_u32(0), bytes.decode_u32(HEIGHT_OFFSET))
	if bytes.size() - HEADER_BYTE_COUNT != restored_size.x * restored_size.y * BYTES_PER_PIXEL:
		return false
	_show_pixels(restored_size, bytes.slice(HEADER_BYTE_COUNT))
	return true

func _show_pixels(shown_size: Vector2i, pixels: PackedByteArray) -> void:
	canvas_size = shown_size
	_pixels = pixels
	_region = PackedByteArray()
	_region.resize(shown_size.x * shown_size.y)
	texture = ImageTexture.create_from_image(current_image())

func current_image() -> Image:
	return Image.create_from_data(canvas_size.x, canvas_size.y, false, Image.FORMAT_LA8, _pixels)

func _update_texture() -> void:
	(texture as ImageTexture).update(current_image())

func _contains(point: Vector2i) -> bool:
	return Rect2i(Vector2i.ZERO, canvas_size).has_point(point)

func _offset(point: Vector2i) -> int:
	return point.y * canvas_size.x + point.x

func _is_open(offset: int, border_index: int) -> bool:
	return _pixels[offset * BYTES_PER_PIXEL] != border_index and _pixels[offset * BYTES_PER_PIXEL + 1] != 0

func _add_seeds(seeds: PackedInt32Array, first: int, last: int, border_index: int) -> void:
	var inside_run = false
	for offset in range(first, last + 1):
		var open = _region[offset] == 0 and _is_open(offset, border_index)
		if open and not inside_run:
			seeds.append(offset)
		inside_run = open
