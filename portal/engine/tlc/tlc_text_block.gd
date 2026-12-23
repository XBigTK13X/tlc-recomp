class_name TlcTextBlock
extends Sprite2D

const DEFAULT_LINE_ADJUSTMENT = 4
const TAB_WIDTH = 40
const TAB_COUNT = 8
const DEFAULT_UNDERLINE_HEIGHT = 2
const TAB = 9
const LINE_FEED = 10
const CARRIAGE_RETURN = 13
const SPACE = 32
const UNDERSCORE = 95

class Run extends RefCounted:
	var text = ""
	var ink = 0
	var underline = false
	var centered = false

class Line extends RefCounted:
	var start = 0
	var end = 0
	var width = 0
	var centered = false
	var offset = 0

var font: TlcBitmapFont = null
var runs: Array[Run] = []
var wrap_width = 0
var origin = Vector2i.ZERO
var line_adjustment = DEFAULT_LINE_ADJUSTMENT
var baseline_offset = 0
var underline_height = DEFAULT_UNDERLINE_HEIGHT
var hides_underlined_underscore = false
var anchor = Vector2i.ZERO
var image: Image = null
var _codes = PackedInt32Array()
var _run_indices = PackedInt32Array()
var _lines: Array[Line] = []
var _end_pen = Vector2i.ZERO

static func text_run(run_text: String, ink: int, underline: bool = false, centered: bool = false) -> Run:
	var created = Run.new()
	created.text = run_text
	created.ink = ink
	created.underline = underline
	created.centered = centered
	return created

static func create(block_font: TlcBitmapFont, block_runs: Array[Run], block_width: int, point: Vector2i, adjustment: int = DEFAULT_LINE_ADJUSTMENT, baseline: int = -1, underline_rows: int = DEFAULT_UNDERLINE_HEIGHT, hide_underscore: bool = false) -> TlcTextBlock:
	var block = TlcTextBlock.new()
	block.font = block_font
	block.runs = block_runs
	block.wrap_width = block_width
	block.origin = point
	block.line_adjustment = adjustment
	block.baseline_offset = block_font.ascent() if baseline < 0 else baseline
	block.underline_height = underline_rows
	block.hides_underlined_underscore = hide_underscore
	block.refresh()
	return block

func _init() -> void:
	centered = false
	use_parent_material = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func set_runs(value: Array[Run]) -> void:
	runs = value
	refresh()

func place(point: Vector2i) -> void:
	origin = point
	position = Vector2(origin - anchor)

func line_advance() -> int:
	return font.line_height() - line_adjustment

func line_count() -> int:
	return _lines.size()

func line_rect(line_index: int) -> Rect2i:
	var line = _lines[line_index]
	return Rect2i(origin.x + line.offset, origin.y + line_index * line_advance(), line.width, line_advance())

func line_rects() -> Array[Rect2i]:
	var rects: Array[Rect2i] = []
	for ii in _lines.size():
		rects.append(line_rect(ii))
	return rects

func text_size() -> Vector2i:
	var widest = 0
	for line in _lines:
		widest = maxi(widest, line.width)
	return Vector2i(widest, _lines.size() * line_advance())

func end_pen() -> Vector2i:
	return origin + _end_pen

func pen_at(character_count: int) -> Vector2i:
	for line_index in _lines.size():
		var line = _lines[line_index]
		if character_count > line.end and line_index < _lines.size() - 1:
			continue
		var pen_x = line.offset
		for ii in range(line.start, mini(character_count, line.end)):
			if _codes[ii] == TAB:
				pen_x = _tab_stop(pen_x, 0)
			elif _codes[ii] != LINE_FEED and _codes[ii] != CARRIAGE_RETURN:
				pen_x += _advance(_codes[ii])
		return origin + Vector2i(pen_x, line_index * line_advance() + baseline_offset)
	return origin

func refresh() -> void:
	_flatten()
	_wrap()
	_paint()
	place(origin)

func _flatten() -> void:
	_codes = PackedInt32Array()
	_run_indices = PackedInt32Array()
	for ii in runs.size():
		for code in TlcBitmapFont.character_codes(runs[ii].text):
			_codes.append(code)
			_run_indices.append(ii)

func _wrap() -> void:
	_lines.clear()
	var line_start = 0
	var pen_x = 0
	var position_index = 0
	var previous = 0
	while position_index < _codes.size():
		var code = _codes[position_index]
		var width_before = pen_x
		var breaks = false
		if code == SPACE or code == TAB:
			while position_index < _codes.size() and (_codes[position_index] == SPACE or _codes[position_index] == TAB):
				pen_x = _tab_stop(pen_x, 0) if _codes[position_index] == TAB else pen_x + _advance(SPACE)
				position_index += 1
			breaks = pen_x + _word_width(position_index) > wrap_width
			previous = _codes[position_index] if position_index < _codes.size() else 0
		else:
			position_index += 1
			if code == CARRIAGE_RETURN or (code == LINE_FEED and previous != CARRIAGE_RETURN):
				breaks = true
			elif code != LINE_FEED:
				pen_x += _advance(code)
				width_before = pen_x
			previous = code
		if breaks:
			_add_line(line_start, position_index, width_before, runs[_run_indices[position_index - 1]].centered)
			line_start = position_index
			pen_x = 0
	var ends_centered = not runs.is_empty() and runs[-1].centered
	_add_line(line_start, _codes.size(), pen_x, ends_centered)

func _add_line(start: int, end: int, width: int, is_centered: bool) -> void:
	var line = Line.new()
	line.start = start
	line.end = end
	line.width = width
	line.centered = is_centered
	line.offset = (wrap_width - width) / 2 if is_centered else 0
	_lines.append(line)

func _advance(code: int) -> int:
	return int(font.glyph_for(code).advance)

func _tab_stop(pen_x: int, left: int) -> int:
	for ii in TAB_COUNT:
		var stop = left + (ii + 1) * TAB_WIDTH
		if pen_x < stop:
			return stop
	return pen_x

func _word_width(start: int) -> int:
	var width = 0
	for ii in range(start, _codes.size()):
		if _codes[ii] in [SPACE, TAB, LINE_FEED, CARRIAGE_RETURN]:
			break
		width += _advance(_codes[ii])
	return width

func _paint() -> void:
	var glyph_rects: Array = []
	var underline_rects: Array = []
	var glyph_height = font.ascent() + font.descent()
	var bounds = Rect2i(0, 0, 1, 1)
	for line_index in _lines.size():
		var line = _lines[line_index]
		var line_top = line_index * line_advance()
		var baseline = line_top + baseline_offset
		var pen_x = line.offset
		for ii in range(line.start, line.end):
			var code = _codes[ii]
			if code == LINE_FEED or code == CARRIAGE_RETURN:
				continue
			if code == TAB:
				pen_x = _tab_stop(pen_x, 0)
				continue
			if code == SPACE:
				pen_x += _advance(code)
				continue
			var run = runs[_run_indices[ii]]
			var glyph = font.glyph_for(code)
			var advance = int(glyph.advance)
			var hidden = hides_underlined_underscore and run.underline and code == UNDERSCORE
			if int(glyph.width) > 0 and not hidden:
				var glyph_rect = Rect2i(pen_x + font.kern_max() + int(glyph.left_offset), baseline - font.ascent(), int(glyph.width), glyph_height)
				glyph_rects.append([glyph_rect, int(glyph.atlas_x), run.ink])
				bounds = bounds.merge(glyph_rect)
			if run.underline and advance > 0:
				var underline_rect = Rect2i(pen_x, line_top + line_advance() - 1, advance, underline_height)
				underline_rects.append([underline_rect, run.ink])
				bounds = bounds.merge(underline_rect)
			pen_x += advance
		_end_pen = Vector2i(pen_x, baseline)
	anchor = -bounds.position
	image = TlcRenderedText.paint(font, bounds, glyph_rects, underline_rects)
	texture = ImageTexture.create_from_image(image)
