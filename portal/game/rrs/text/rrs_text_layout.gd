class_name RrsTextLayout
extends RefCounted

const SPACE = 32
const BOARD_KIND = "board"
const SCREEN_MARK = 126
const BOARD_MARK = 124
const CENTERED = "center"
const TEXT_COMMAND = "text"
const HOT_SPOT_COMMAND = "hot_spot"
const BOARD_OFFSET_LEFT = 72
const BOARD_OFFSET_TOP = 50
const BOARD_OFFSET_RIGHT = 68
const UNDERLINE_DROP = 2
const UNDERLINE_HEIGHT = 1
const SHEET_KEY = "rrs_text"

var image: Image
var texture: ImageTexture
var origin = Vector2i.ZERO
var hot_rectangles: Array[Rect2i] = []

var _font: TlcBitmapFont
var _is_board = false
var _ink = 0
var _marked_ink = 0
var _is_marked = false
var _glyph_rects: Array = []
var _underline_rects: Array = []
var _bounds = Rect2i()

static func create(font: TlcBitmapFont, layout: Dictionary, chapter: int, page: int, ink: int, marked_ink: int) -> RrsTextLayout:
	var created = RrsTextLayout.new()
	created._font = font
	created._is_board = layout.kind == BOARD_KIND
	created._ink = ink
	created._marked_ink = marked_ink
	var section = find_section(layout, chapter, page)
	for command in section.commands:
		if command.command == TEXT_COMMAND:
			created._draw_block(command)
	created._find_hot_rectangles(section)
	created._paint()
	return created

static func find_section(layout: Dictionary, chapter: int, page: int = 0) -> Dictionary:
	if chapter == 0:
		return layout.sections[0]
	for section in layout.sections:
		if int(section.section[0]) == chapter and int(section.section[1]) == page:
			return section
	assert(false, "no text section %d,%d" % [chapter, page])
	return {}

func create_sprite() -> Sprite2D:
	var sprite = Sprite2D.new()
	sprite.centered = false
	sprite.use_parent_material = true
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.texture = texture
	sprite.position = Vector2(origin)
	return sprite

func create_sheet() -> TlcAnimationSheet:
	var events: Array[TlcAnimationEvent] = [TlcAnimationEvent.create(0, 0, 0, 0)]
	var regions: Array[Rect2i] = [Rect2i(Vector2i.ZERO, image.get_size())]
	return TlcAnimationSheet.create(SHEET_KEY, [events], regions, texture)

func _draw_block(block: Dictionary) -> void:
	var line_height = int(block.line_height)
	var left = int(block.rectangle[0])
	var right = int(block.rectangle[2])
	var baseline = int(block.rectangle[1])
	if _is_board:
		left += BOARD_OFFSET_LEFT
		right += BOARD_OFFSET_RIGHT
		baseline += BOARD_OFFSET_TOP
	else:
		baseline += int(block.skipped_lines) * line_height
	var mark = BOARD_MARK if _is_board else SCREEN_MARK
	for runs in block.lines:
		var pieces = PackedStringArray()
		for run in runs:
			pieces.append(run.text)
		var codes = RrsMacRoman.codes(String.chr(mark).join(pieces))
		if codes.is_empty():
			baseline += line_height
			continue
		var start = 0
		while start < codes.size():
			baseline += line_height
			var end = _wrap_end(codes, start, right - left)
			var chunk = codes.slice(start, end)
			var pen_x = left
			if block.alignment == CENTERED:
				pen_x = (left + right - _measure(chunk)) / 2
			_draw_chunk(chunk, mark, pen_x, baseline)
			start = end

func _wrap_end(codes: PackedInt32Array, start: int, width: int) -> int:
	var used = 0
	var break_end = 0
	var index = start
	while index < codes.size():
		var code = codes[index]
		used += _advance(code)
		var is_past = used >= width if _is_board else used > width
		if code != SPACE and is_past:
			break
		if code == SPACE or index == codes.size() - 1:
			break_end = index + 1
		index += 1
	if break_end > 0:
		return break_end
	return maxi(index, start + 1)

func _draw_chunk(chunk: PackedInt32Array, mark: int, pen_x: int, baseline: int) -> void:
	var segment_start = 0
	while segment_start < chunk.size():
		var mark_index = chunk.find(mark, segment_start)
		var segment_end = chunk.size() if mark_index < 0 else mark_index
		var segment = chunk.slice(segment_start, segment_end)
		var drawn = segment.duplicate()
		while not drawn.is_empty() and drawn[-1] == SPACE:
			drawn.remove_at(drawn.size() - 1)
		_draw_segment(drawn, pen_x, baseline)
		if mark_index < 0:
			return
		_is_marked = not _is_marked
		pen_x += _measure(segment)
		segment_start = mark_index + 1

func _draw_segment(codes: PackedInt32Array, pen_x: int, baseline: int) -> void:
	var ink = _marked_ink if _is_board and _is_marked else _ink
	var glyph_x = pen_x
	for code in codes:
		var glyph = _font.glyph_for(code)
		if code != SPACE and int(glyph.width) > 0:
			var glyph_rect = Rect2i(glyph_x + _font.kern_max() + int(glyph.left_offset), baseline - _font.ascent(), int(glyph.width), _font.ascent() + _font.descent())
			_glyph_rects.append([glyph_rect, int(glyph.atlas_x), ink])
			_include(glyph_rect)
		glyph_x += int(glyph.advance)
	if _is_marked and not _is_board:
		var underline_rect = Rect2i(pen_x, baseline + UNDERLINE_DROP, _measure(codes) + 1, UNDERLINE_HEIGHT)
		_underline_rects.append([underline_rect, ink])
		_include(underline_rect)

func _advance(code: int) -> int:
	return int(_font.glyph_for(code).advance)

func _measure(codes: PackedInt32Array) -> int:
	var width = 0
	for code in codes:
		width += _advance(code)
	return width

func _include(rect: Rect2i) -> void:
	_bounds = rect if _bounds.size == Vector2i.ZERO else _bounds.merge(rect)

func _find_hot_rectangles(section: Dictionary) -> void:
	var text_tops: Array = []
	var line_height = 0
	for command in section.commands:
		if command.command == TEXT_COMMAND:
			text_tops.append(int(command.rectangle[1]))
		if command.has("line_height"):
			line_height = int(command.line_height)
	for command in section.commands:
		if command.command != HOT_SPOT_COMMAND:
			continue
		var text_top: int = text_tops.min()
		var left = int(command.rectangle[0])
		var top = int(command.rectangle[1])
		var line_count = (int(command.rectangle[3]) - text_top) / line_height + 1
		var bottom = text_top + line_count * line_height
		hot_rectangles.append(Rect2i(left, top, int(command.rectangle[2]) - left, bottom - top))

func _paint() -> void:
	if _bounds.size == Vector2i.ZERO:
		_bounds = Rect2i(0, 0, 1, 1)
	origin = _bounds.position
	image = TlcRenderedText.paint(_font, _bounds, _glyph_rects, _underline_rects)
	texture = ImageTexture.create_from_image(image)
