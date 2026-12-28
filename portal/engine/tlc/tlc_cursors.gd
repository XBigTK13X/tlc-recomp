class_name TlcCursors
extends RefCounted

const MAXIMUM_CURSOR_EDGE = 256

var window_scale = 1.0
var current_name = ""
var is_hidden = false
var is_outside_game = false
var _cursors: Dictionary = {}
var _palette: PackedByteArray = PackedByteArray()

func set_window_scale(scale_factor: float) -> void:
	var previous_steps = scale_steps()
	window_scale = scale_factor
	if current_name != "" and scale_steps() != previous_steps:
		var shown_name = current_name
		current_name = ""
		set_cursor(shown_name)

func set_palette(palette_bytes: PackedByteArray) -> void:
	_palette = palette_bytes

func add_cursor(cursor_name: String, atlas_image: Image, region: Rect2i, hot_point: Vector2i) -> void:
	_cursors[cursor_name] = {"region": region, "hot_spot": hot_point, "image": atlas_image}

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
	var padded_size = region.size.max(entry.hot_spot + Vector2i.ONE)
	var colored = Image.create(padded_size.x, padded_size.y, false, Image.FORMAT_RGBA8)
	for row in region.size.y:
		for column in region.size.x:
			var sample = source.get_pixel(region.position.x + column, region.position.y + row)
			if sample.a <= 0.0:
				continue
			colored.set_pixel(column, row, _color_of(sample))
	var steps = scale_steps()
	if steps > 1:
		colored.resize(padded_size.x * steps, padded_size.y * steps, Image.INTERPOLATE_NEAREST)
	return colored

func _color_of(sample: Color) -> Color:
	if _palette.is_empty():
		return sample
	var index = roundi(sample.r * 255.0)
	if _palette.size() < (index + 1) * 3:
		return Color.WHITE
	return Color8(_palette[index * 3], _palette[index * 3 + 1], _palette[index * 3 + 2])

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

func hide_cursor() -> void:
	_set_hidden(true)

func show_cursor() -> void:
	_set_hidden(false)

func set_outside_game(outside: bool) -> void:
	if outside == is_outside_game:
		return
	is_outside_game = outside
	_apply_visibility()

func pointer_shown() -> bool:
	return is_outside_game or not is_hidden

func restore() -> void:
	show_cursor()
	current_name = ""
	if _is_active_platform():
		Input.set_custom_mouse_cursor(null, Input.CURSOR_ARROW)

func _set_hidden(hidden: bool) -> void:
	if hidden == is_hidden:
		return
	is_hidden = hidden
	_apply_visibility()

func _apply_visibility() -> void:
	if _is_active_platform():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if pointer_shown() else Input.MOUSE_MODE_HIDDEN

func _is_active_platform() -> bool:
	if OS.has_feature("android"):
		return false
	return DisplayServer.get_name() != "headless"
