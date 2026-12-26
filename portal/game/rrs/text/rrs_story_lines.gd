class_name RrsStoryLines
extends RefCounted

const SIDE_MARGIN = 4
const HIT_DROP = 6
const NEAR_EDGE = 2
const NEWLINE = "\n"
const SPACE = " "
const NOWHERE = -1

var text = ""
var width_limit = 0
var line_height = 0
var line_limit = 0
var starts = PackedInt32Array()
var ends = PackedInt32Array()
var _advances = PackedInt32Array()

static func create(font: TlcBitmapFont, value: String, box_size: Vector2i, height: int) -> RrsStoryLines:
	var lines = RrsStoryLines.new()
	lines.text = value
	lines.width_limit = box_size.x - SIDE_MARGIN * 2
	lines.line_height = height
	lines.line_limit = box_size.y / height
	for code in RrsMacRoman.codes(value):
		lines._advances.append(int(font.glyph_for(code).advance))
	lines._break_lines()
	return lines

func count() -> int:
	return starts.size()

func visible_count() -> int:
	return mini(count(), line_limit)

func line_text(line: int) -> String:
	return text.substr(starts[line], ends[line] - starts[line])

func line_of(index: int) -> int:
	return starts.bsearch(index, false) - 1

func is_visible(index: int) -> bool:
	return line_of(index) < line_limit

func width_between(from: int, to: int) -> int:
	var width = 0
	for ii in range(from, to):
		width += _advances[ii]
	return width

func offset_of(index: int) -> Vector2i:
	var line = line_of(index)
	if line >= line_limit:
		line = line_limit - 1
		index = ends[line]
	return Vector2i(SIDE_MARGIN + width_between(starts[line], index), line * line_height)

func index_at(offset: Vector2i) -> int:
	var drop = offset.y - HIT_DROP
	var reach = offset.x - SIDE_MARGIN
	if drop < 0 or reach < 0:
		return NOWHERE
	var line = maxi(drop - 1, 0) / line_height
	if line >= visible_count():
		return NOWHERE
	var pen = 0
	for ii in range(starts[line], ends[line]):
		pen += _advances[ii]
		if reach <= pen:
			return _within_line(line, ii + 1 if reach > pen - NEAR_EDGE else ii)
	return _within_line(line, ends[line])

func selection_rect(line: int, from: int, to: int) -> Rect2i:
	var top = line * line_height + 1
	if starts[line] == ends[line]:
		var covers_break = from <= starts[line] and to > starts[line]
		return Rect2i(SIDE_MARGIN, top, width_limit, line_height - 1) if covers_break else Rect2i()
	var first = clampi(from, starts[line], ends[line])
	var last = clampi(to, starts[line], ends[line])
	if first >= last:
		return Rect2i()
	return Rect2i(SIDE_MARGIN + width_between(starts[line], first), top, width_between(first, last), line_height - 1)

func _within_line(line: int, index: int) -> int:
	var splits_word = line + 1 < count() and starts[line + 1] == ends[line]
	return mini(index, ends[line] - 1) if splits_word else index

func _break_lines() -> void:
	var start = 0
	var width = 0
	var last_space = NOWHERE
	var index = 0
	starts.append(0)
	while index < text.length():
		var character = text[index]
		var next = NOWHERE
		if character == NEWLINE:
			ends.append(index)
			next = index + 1
		elif width + _advances[index] > width_limit and index > start:
			ends.append(index if last_space == NOWHERE else last_space)
			next = index if last_space == NOWHERE else last_space + 1
		if next != NOWHERE:
			starts.append(next)
			start = next
			index = next
			width = 0
			last_space = NOWHERE
			continue
		if character == SPACE:
			last_space = index
		width += _advances[index]
		index += 1
	ends.append(text.length())
