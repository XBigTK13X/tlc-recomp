class_name Rr3PressPageView
extends Node2D

const SHEET = "sheet"
const CEL = "cel"

var rules: Rr3PressRules = null
var font: TlcBitmapFont = null
var pictures: Dictionary = {}
var clip = Rr3Assets.PRESS_PAGE_RECT
var placements: Array = []

static func create(view_rules: Rr3PressRules, view_font: TlcBitmapFont, view_pictures: Dictionary) -> Rr3PressPageView:
	var view = Rr3PressPageView.new()
	view.rules = view_rules
	view.font = view_font
	view.pictures = view_pictures
	view.use_parent_material = true
	return view

static func picture_entry(sheet: TlcAnimationSheet, cel_index: int) -> Dictionary:
	return {SHEET: sheet, CEL: cel_index}

func picture_size(picture: Rr3PressRules.Picture) -> Vector2i:
	var entry: Dictionary = pictures[picture]
	return entry[SHEET].cel_size(entry[CEL])

func refresh() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	placements.clear()
	for line in rules.visible_lines():
		var entry: Rr3PressRow = rules.rows[line.row]
		match entry.kind:
			Rr3PressRow.Kind.TEXT:
				_draw_text(line.row, entry.text, line.y)
			Rr3PressRow.Kind.PICTURE:
				_draw_picture(line.row, entry, line.y)
			Rr3PressRow.Kind.CONTINUATION:
				if line.shift != 0:
					_draw_picture(line.row, entry, line.y + line.shift)

static func text_runs(text: String) -> Array:
	var runs: Array = []
	var underline = false
	var segment = ""
	var position = 0
	while position < text.length():
		if text.unicode_at(position) != Rr3PressRules.CONTROL_MARK:
			segment += text[position]
			position += 1
			continue
		runs.append({"text": segment, "underline": underline})
		segment = ""
		var closing = text.find(String.chr(Rr3PressRules.CONTROL_MARK), position + 2)
		if closing < 0:
			break
		if closing == position + 2 and text.unicode_at(position + 1) == Rr3Assets.PRESS_UNDERLINE_CODE:
			underline = not underline
		position = closing + 1
	runs.append({"text": segment, "underline": underline})
	return runs.filter(func(run): return not run.text.is_empty())

func _draw_text(row: int, text: String, top: int) -> void:
	var point = Vector2i(clip.position.x, top)
	placements.append({"row": row, "kind": Rr3PressRow.Kind.TEXT, "point": point})
	var pen_x = point.x
	var baseline = top + Rr3Assets.PRESS_TEXT_BASELINE
	for run in text_runs(text):
		pen_x = _draw_segment(run.text, pen_x, baseline, run.underline)

func _draw_segment(segment: String, pen_x: int, baseline: int, underline: bool) -> int:
	var rendered = font.rendered_text(segment, Rr3Assets.PRESS_TEXT_INK, underline)
	_add_clipped(rendered.texture, Rect2i(Vector2i.ZERO, rendered.size()), Vector2i(pen_x, baseline) - rendered.anchor)
	return pen_x + rendered.measured_width

func _draw_picture(row: int, entry: Rr3PressRow, top: int) -> void:
	var picture: Dictionary = pictures[entry.picture]
	var sheet: TlcAnimationSheet = picture[SHEET]
	var point = Vector2i(clip.position.x + entry.left, top)
	placements.append({"row": row, "kind": entry.kind, "point": point, "picture": entry.picture})
	_add_clipped(sheet.atlas_texture, sheet.cel_regions[picture[CEL]], point)

func _add_clipped(texture: Texture2D, source: Rect2i, point: Vector2i) -> void:
	var target = Rect2i(point, source.size).intersection(clip)
	if target.size.x <= 0 or target.size.y <= 0:
		return
	var sprite = Sprite2D.new()
	sprite.centered = false
	sprite.use_parent_material = true
	sprite.texture = texture
	sprite.region_enabled = true
	sprite.region_rect = Rect2(Rect2i(source.position + target.position - point, target.size))
	sprite.position = Vector2(target.position)
	add_child(sprite)
