class_name RrkCursors
extends RefCounted

const HOT_SPOT_SEQUENCE = "HotSpot"
const MAXIMUM_CURSOR_EDGE = 256

var window_scale = 1.0
var current_name = ""
var _cursors: Dictionary = {}
var _palette: PackedByteArray = PackedByteArray()

func set_palette(palette_bytes: PackedByteArray) -> void:
	_palette = palette_bytes

func add_cursor(cursor_name: String, description: Dictionary, atlas_image: Image) -> void:
	var cel = description.cels[0]
	var region = Rect2i(int(cel.atlas_x), int(cel.atlas_y), int(cel.width), int(cel.height))
	var hot_spot = Vector2i.ZERO
	var sequence = description.sequences.get(HOT_SPOT_SEQUENCE, {})
	if sequence.has("placements") and not sequence.placements.is_empty():
		var placement = sequence.placements[0]
		hot_spot = Vector2i(int(placement.x), int(placement.y))
	_cursors[cursor_name] = {"region": region, "hot_spot": hot_spot, "image": atlas_image}

func has_cursor(cursor_name: String) -> bool:
	return _cursors.has(cursor_name)

func cursor_names() -> Array:
	return _cursors.keys()

func hot_spot(cursor_name: String) -> Vector2i:
	if not _cursors.has(cursor_name):
		return Vector2i.ZERO
	return _cursors[cursor_name].hot_spot

func cursor_size(cursor_name: String) -> Vector2i:
	if not _cursors.has(cursor_name):
		return Vector2i.ZERO
	return _cursors[cursor_name].region.size

func scale_steps() -> int:
	return maxi(1, roundi(window_scale))

func scaled_hot_spot(cursor_name: String) -> Vector2i:
	return hot_spot(cursor_name) * scale_steps()

func cursor_image(cursor_name: String) -> Image:
	if not _cursors.has(cursor_name):
		return null
	var entry: Dictionary = _cursors[cursor_name]
	var source: Image = entry.image
	var region: Rect2i = entry.region
	var colored = Image.create(region.size.x, region.size.y, false, Image.FORMAT_RGBA8)
	for row in region.size.y:
		for column in region.size.x:
			var sample = source.get_pixel(region.position.x + column, region.position.y + row)
			if sample.a <= 0.0:
				continue
			var index = roundi(sample.r * 255.0)
			var color = Color.WHITE
			if _palette.size() >= (index + 1) * 3:
				color = Color8(_palette[index * 3], _palette[index * 3 + 1], _palette[index * 3 + 2])
			colored.set_pixel(column, row, color)
	var steps = scale_steps()
	if steps > 1:
		colored.resize(region.size.x * steps, region.size.y * steps, Image.INTERPOLATE_NEAREST)
	return colored

func set_cursor(cursor_name: String) -> void:
	if not _cursors.has(cursor_name) or cursor_name == current_name:
		return
	current_name = cursor_name
	if not _is_active_platform():
		return
	var image = cursor_image(cursor_name)
	var hot_point = scaled_hot_spot(cursor_name)
	if image.get_width() > MAXIMUM_CURSOR_EDGE or image.get_height() > MAXIMUM_CURSOR_EDGE:
		return
	Input.set_custom_mouse_cursor(ImageTexture.create_from_image(image), Input.CURSOR_ARROW, Vector2(hot_point))

func restore() -> void:
	current_name = ""
	if _is_active_platform():
		Input.set_custom_mouse_cursor(null, Input.CURSOR_ARROW)

func _is_active_platform() -> bool:
	if OS.has_feature("android"):
		return false
	return DisplayServer.get_name() != "headless"
