class_name NfntLabel
extends Node2D

var _font_meta: Dictionary = {}
var _atlas_tex: Texture2D = null
var _glyphs_by_code: Dictionary = {}
var _text_value: String = ""
var _fg_color: Color = Color.BLACK
var _centered: bool = false
var _underlined: bool = false

func _get_game_data() -> Node:
	if is_inside_tree():
		return get_node_or_null("/root/GameData")
	var main_loop = Engine.get_main_loop()
	if main_loop is SceneTree:
		return main_loop.root.get_node_or_null("GameData")
	return null

func setup(source_name: String, font_id: int, text_value: String, fg_color: Color = Color.BLACK, centered: bool = false, underlined: bool = false):
	var game_data = _get_game_data()
	if game_data == null:
		return
	_font_meta = game_data.get_font_meta(source_name, font_id)
	_glyphs_by_code.clear()
	for glyph_entry in _font_meta.get("glyphs", []):
		if glyph_entry is Dictionary:
			var code_val = int(glyph_entry.get("char_code", -1))
			if code_val >= 0:
				_glyphs_by_code[code_val] = glyph_entry
	var atlas_file = str(_font_meta.get("atlas_file", ""))
	if not atlas_file.is_empty():
		_atlas_tex = game_data.load_texture("fonts/" + source_name + "/" + atlas_file)
	else:
		_atlas_tex = null
	_text_value = text_value
	_fg_color = fg_color
	_centered = centered
	_underlined = underlined
	queue_redraw()

func set_text(text_value: String):
	if _text_value != text_value:
		_text_value = text_value
		queue_redraw()

func set_color(fg_color: Color):
	if _fg_color != fg_color:
		_fg_color = fg_color
		queue_redraw()

func measure_width(text_value: String) -> int:
	var total_width = 0
	for ii in range(text_value.length()):
		var char_code = text_value.unicode_at(ii)
		if _glyphs_by_code.has(char_code):
			total_width += int(_glyphs_by_code[char_code].get("advance_width", 0))
	return total_width

func _draw():
	if _atlas_tex == null or _font_meta.is_empty() or _text_value.is_empty():
		return
	var total_width = measure_width(_text_value)
	var start_x = -float(total_width) * 0.5 if _centered else 0.0
	var cursor_x = start_x
	var f_rect_height = float(_font_meta.get("f_rect_height", 0))
	var kern_max = float(_font_meta.get("kern_max", 0))
	for ii in range(_text_value.length()):
		var char_code = _text_value.unicode_at(ii)
		if not _glyphs_by_code.has(char_code):
			continue
		var glyph: Dictionary = _glyphs_by_code[char_code]
		var bitmap_width = float(glyph.get("bitmap_width", 0))
		var glyph_offset = float(glyph.get("glyph_offset", 0))
		var advance_width = float(glyph.get("advance_width", 0))
		if bitmap_width > 0.0 and f_rect_height > 0.0:
			var atlas_x = float(glyph.get("atlas_x", 0))
			var atlas_y = float(glyph.get("atlas_y", 0))
			var dest_rect = Rect2(cursor_x + kern_max + glyph_offset, 0.0, bitmap_width, f_rect_height)
			var src_rect = Rect2(atlas_x, atlas_y, bitmap_width, f_rect_height)
			draw_texture_rect_region(_atlas_tex, dest_rect, src_rect, _fg_color)
		cursor_x += advance_width
	if _underlined and total_width > 0:
		var line_y = float(_font_meta.get("ascent", 0)) + 1.0
		draw_line(Vector2(start_x, line_y), Vector2(start_x + float(total_width), line_y), _fg_color, 1.0)
