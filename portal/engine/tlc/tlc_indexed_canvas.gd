class_name TlcIndexedCanvas
extends Sprite2D

const BYTES_PER_PIXEL = 2
const HEADER_BYTE_COUNT = 8
const HEIGHT_OFFSET = 4
const NO_SAMPLE = -1
const OPAQUE = 255
const SPREAD_NEIGHBORS: Array[Vector2i] = [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN]

var canvas_size = Vector2i.ZERO
var _pixels = PackedByteArray()
var _region = PackedByteArray()
var _spread_marks = PackedByteArray()
var _spread_edge = PackedInt32Array()
var _spread_from = NO_SAMPLE
var _spread_to = NO_SAMPLE

static func recolored(picture: Image, from_index: int, to_index: int) -> Image:
	var bytes = picture.get_data()
	for offset in range(0, bytes.size(), BYTES_PER_PIXEL):
		if bytes[offset] == from_index:
			bytes[offset] = to_index
	return Image.create_from_data(picture.get_width(), picture.get_height(), false, Image.FORMAT_LA8, bytes)

static func line_points(from_point: Vector2i, to_point: Vector2i) -> Array[Vector2i]:
	var start = from_point
	var delta = to_point - from_point
	if delta.x < 0 or (delta.x == 0 and delta.y < 0):
		start = to_point
		delta = -delta
	var rise = absi(delta.y)
	var steep = rise > delta.x
	var long_length = rise if steep else delta.x
	var short_length = delta.x if steep else rise
	var long_step = Vector2i(0, signi(delta.y)) if steep else Vector2i(1, 0)
	var short_step = Vector2i(1, 0) if steep else Vector2i(0, signi(delta.y))
	var error = short_length * 2 - long_length
	var point = start
	var points: Array[Vector2i] = []
	for ii in long_length + 1:
		points.append(point)
		point += long_step
		if error >= 0 and short_length > 0:
			point += short_step
			error -= long_length * 2
		error += short_length * 2
	return points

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

func load_blank(blank_size: Vector2i, index: int) -> bool:
	if blank_size.x <= 0 or blank_size.y <= 0:
		return false
	var pixels = PackedByteArray()
	pixels.resize(blank_size.x * blank_size.y * BYTES_PER_PIXEL)
	for offset in range(0, pixels.size(), BYTES_PER_PIXEL):
		pixels[offset] = index
		pixels[offset + 1] = OPAQUE
	_show_pixels(blank_size, pixels)
	return true

func stamp(picture: Image, point: Vector2i) -> bool:
	if not _can_stamp(picture) or not _blit(picture.get_data(), picture.get_size(), point):
		return false
	_update_texture()
	return true

func stroke(brush: Image, from_point: Vector2i, to_point: Vector2i) -> bool:
	if not _can_stamp(brush):
		return false
	var bytes = brush.get_data()
	var brush_size = brush.get_size()
	var changed = false
	for point in line_points(from_point, to_point):
		if _blit(bytes, brush_size, point - brush_size / 2):
			changed = true
	if changed:
		_update_texture()
	return changed

func start_spread(point: Vector2i, index: int) -> bool:
	stop_spread()
	if not _contains(point):
		return false
	var offset = _offset(point)
	_spread_from = _pixels[offset * BYTES_PER_PIXEL]
	_spread_to = index
	_spread_marks.resize(canvas_size.x * canvas_size.y)
	_spread_marks[offset] = 1
	_spread_edge.append(offset)
	_pixels[offset * BYTES_PER_PIXEL] = index
	_update_texture()
	return true

func spread(pick: Callable, step_count: int = 1) -> bool:
	if not is_spreading():
		return false
	for ii in step_count:
		if not _spread_step(pick):
			stop_spread()
			break
	_update_texture()
	return is_spreading()

func is_spreading() -> bool:
	return not _spread_edge.is_empty()

func stop_spread() -> void:
	_spread_marks = PackedByteArray()
	_spread_edge = PackedInt32Array()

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
	stop_spread()
	texture = ImageTexture.create_from_image(current_image())

func current_image() -> Image:
	return Image.create_from_data(canvas_size.x, canvas_size.y, false, Image.FORMAT_LA8, _pixels)

func _update_texture() -> void:
	(texture as ImageTexture).update(current_image())

func _can_stamp(picture: Image) -> bool:
	return texture != null and picture != null and picture.get_format() == Image.FORMAT_LA8

func _blit(bytes: PackedByteArray, picture_size: Vector2i, corner: Vector2i) -> bool:
	var shown = Rect2i(corner, picture_size).intersection(Rect2i(Vector2i.ZERO, canvas_size))
	var changed = false
	for row in range(shown.position.y, shown.end.y):
		var source = ((row - corner.y) * picture_size.x + shown.position.x - corner.x) * BYTES_PER_PIXEL
		var target = (row * canvas_size.x + shown.position.x) * BYTES_PER_PIXEL
		for ii in shown.size.x:
			if bytes[source + 1] != 0 and (_pixels[target] != bytes[source] or _pixels[target + 1] != bytes[source + 1]):
				_pixels[target] = bytes[source]
				_pixels[target + 1] = bytes[source + 1]
				changed = true
			source += BYTES_PER_PIXEL
			target += BYTES_PER_PIXEL
	return changed

func _spread_step(pick: Callable) -> bool:
	var width = canvas_size.x
	var height = canvas_size.y
	var taken = PackedInt32Array()
	var still_open = PackedInt32Array()
	for offset in _spread_edge:
		var column = offset % width
		var row = offset / width
		var has_unmarked = false
		for neighbor in SPREAD_NEIGHBORS:
			var next_column = column + neighbor.x
			var next_row = row + neighbor.y
			if next_column < 0 or next_column >= width or next_row < 0 or next_row >= height:
				continue
			var next = next_row * width + next_column
			if _spread_marks[next] != 0:
				continue
			if _pixels[next * BYTES_PER_PIXEL] != _spread_from or not pick.call():
				has_unmarked = true
				continue
			_pixels[next * BYTES_PER_PIXEL] = _spread_to
			_spread_marks[next] = 1
			taken.append(next)
		if has_unmarked:
			still_open.append(offset)
	still_open.append_array(taken)
	_spread_edge = still_open
	return not taken.is_empty()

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
