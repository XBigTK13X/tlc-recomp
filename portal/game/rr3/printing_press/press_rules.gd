class_name Rr3PressRules
extends RefCounted

const ROW_COUNT = 106
const COLUMN_ROWS = 53
const ROW_HEIGHT = 22
const PAGE_WIDTH = 340
const COLUMN_MARGIN = 41
const CENTERED = 0x7fff
const VIEW_ROWS = 18
const VIEW_INDEX_LIMIT = 86
const LAST_TOP_ROW = 72
const PRINT_BAND_ROWS = 8
const PRINT_BANDS = 7
const PRINT_WIDTH = 765
const PRINT_HEIGHT = 1169
const RULE_TOP = 154

const VIEW_TOP = 10
const VIEW_SPLIT = 44
const FIRST_COLUMN_SKIP = 8
const SECOND_COLUMN_SKIP = 18
const LAST_BAND_ROW = 52
const END_STRIP_INSET = 20
const RIGHT_MASTHEAD_X = -42
const CONTROL_MARK = 0xff
const SPACE = " "
const PLACEHOLDER = "%s"

const LEFT_MASTHEAD_ROW = 0
const RIGHT_MASTHEAD_ROW = 53
const BYLINE_ROW = 8
const SCOOP_HEADLINE_ROW = 10
const SCOOP_STORY_ROW = 14
const CLUE_HEADLINE_ROW = 28
const CLUE_STORY_ROW = 32
const COPYRIGHT_ROW = 52
const DATE_ROW = 61
const PEEK_HEADLINE_ROW = 63
const PEEK_STORY_ROW = 67
const ED_HEADLINE_ROW = 76
const ED_STORY_ROW = 80
const END_STRIP_ROW = 105

enum Picture { LEFT_MASTHEAD, RIGHT_MASTHEAD, SCOOP_HEADLINE, CLUE_HEADLINE, PEEK_HEADLINE, ED_HEADLINE, END_STRIP }
enum Story { SCOOP, CLUE_HOUNDS, SNEAK_PEEK, ED_WORDS }

var rows: Array[Rr3PressRow] = []
var top_row = 0
var _advance: Callable
var _picture_sizes: Dictionary = {}

static func create(advance: Callable, picture_sizes: Dictionary) -> Rr3PressRules:
	var rules = Rr3PressRules.new()
	rules._advance = advance
	rules._picture_sizes = picture_sizes
	rules._clear_rows()
	return rules

static func paper_text(story: Story, raw: String, player_name: String) -> String:
	if story == Story.SCOOP:
		return raw.replace(PLACEHOLDER, player_name)
	return strip_controls(raw)

static func strip_controls(text: String) -> String:
	var stripped = ""
	var position = 0
	while position < text.length():
		if text.unicode_at(position) == CONTROL_MARK:
			position = _after_control(text, position)
			continue
		stripped += text[position]
		position += 1
	return stripped

static func _after_control(text: String, position: int) -> int:
	var closing = text.find(String.chr(CONTROL_MARK), position + 2)
	if closing < 0:
		return text.length()
	return closing + 1

static func _is_break(character: String) -> bool:
	return character == "\r" or character == "\n"

func wrap(text: String) -> PackedStringArray:
	var lines = PackedStringArray()
	var start = 0
	while start < text.length():
		var width = 0
		var position = start
		var has_space = false
		while width <= PAGE_WIDTH and position < text.length() and not _is_break(text[position]):
			if text.unicode_at(position) == CONTROL_MARK:
				position = _after_control(text, position)
				continue
			has_space = has_space or text[position] == SPACE
			width += _advance.call(text.unicode_at(position))
			position += 1
		if width <= PAGE_WIDTH:
			lines.append(text.substr(start, position - start))
			start = position + 1 if position < text.length() else position
		elif has_space:
			var break_position = text.rfind(SPACE, position - 1)
			lines.append(text.substr(start, break_position - start))
			start = break_position
			while start < text.length() and text[start] == SPACE:
				start += 1
		else:
			var end = maxi(position - 1, start + 1)
			lines.append(text.substr(start, end - start))
			start = end
	return lines

func build_page(stories: Dictionary, byline: String, copyright: String, date_line: String) -> void:
	_clear_rows()
	top_row = 0
	_put_picture(LEFT_MASTHEAD_ROW, Picture.LEFT_MASTHEAD, COLUMN_MARGIN)
	_put_picture(RIGHT_MASTHEAD_ROW, Picture.RIGHT_MASTHEAD, RIGHT_MASTHEAD_X)
	_put_text(BYLINE_ROW, byline)
	_put_picture(SCOOP_HEADLINE_ROW, Picture.SCOOP_HEADLINE, CENTERED)
	_put_story(SCOOP_STORY_ROW, stories[Story.SCOOP])
	_put_picture(CLUE_HEADLINE_ROW, Picture.CLUE_HEADLINE, CENTERED)
	_put_story(CLUE_STORY_ROW, stories[Story.CLUE_HOUNDS])
	_put_text(COPYRIGHT_ROW, copyright)
	_put_text(DATE_ROW, date_line)
	_put_picture(PEEK_HEADLINE_ROW, Picture.PEEK_HEADLINE, CENTERED)
	_put_story(PEEK_STORY_ROW, stories[Story.SNEAK_PEEK])
	_put_picture(ED_HEADLINE_ROW, Picture.ED_HEADLINE, CENTERED)
	_put_story(ED_STORY_ROW, stories[Story.ED_WORDS])
	var strip_size: Vector2i = _picture_sizes[Picture.END_STRIP]
	_put_picture(END_STRIP_ROW, Picture.END_STRIP, PAGE_WIDTH - END_STRIP_INSET - strip_size.x)

static func date_text(date_format_parts: Dictionary, weekday_names: Array, month_names: Array, date: Dictionary) -> String:
	var format: String = date_format_parts["format"]
	return format % [weekday_names[date["weekday"]], month_names[date["month"] - 1], date["day"], date["year"]]

func view_row(index: int) -> int:
	if index < VIEW_SPLIT:
		return index + FIRST_COLUMN_SKIP
	return index + SECOND_COLUMN_SKIP

func visible_lines() -> Array:
	var lines: Array = []
	for ii in VIEW_ROWS:
		var index = top_row + ii
		if index >= VIEW_INDEX_LIMIT:
			break
		var row = view_row(index)
		var shift = _continuation_shift(row) if ii == 0 else 0
		lines.append({"row": row, "y": VIEW_TOP + ii * ROW_HEIGHT, "shift": shift})
	return lines

func scroll_by(step: int) -> bool:
	return set_top_row(top_row + step)

func set_top_row(row: int) -> bool:
	var clamped = clampi(row, 0, LAST_TOP_ROW)
	if clamped == top_row:
		return false
	top_row = clamped
	return true

func print_rows() -> Array:
	var placed: Array = []
	for band in PRINT_BANDS:
		for column in 2:
			for ii in PRINT_BAND_ROWS:
				var column_row = band * PRINT_BAND_ROWS + ii
				if column_row >= COLUMN_ROWS or (band == PRINT_BANDS - 1 and column_row != LAST_BAND_ROW):
					continue
				var row = column * COLUMN_ROWS + column_row
				var entry = rows[row]
				if entry.kind == Rr3PressRow.Kind.EMPTY or (entry.kind == Rr3PressRow.Kind.CONTINUATION and ii != 0):
					continue
				var column_x = column * (PAGE_WIDTH + COLUMN_MARGIN)
				var text_x = column * COLUMN_MARGIN
				var left = column_x + (text_x if entry.kind == Rr3PressRow.Kind.TEXT else text_x + _picture_left(entry))
				placed.append({"row": row, "position": Vector2i(left, column_row * ROW_HEIGHT), "shift": _continuation_shift(row)})
	return placed

func export_text(headings: Dictionary, title: String, byline: String, stories: Dictionary) -> String:
	var sections = PackedStringArray([title, byline])
	for story in Story.values():
		sections.append(headings[story])
		sections.append(strip_controls(stories[story]))
	var exported = "\r\r".join(sections) + "\r"
	return exported.replace("\r\n", "\r").replace("\n", "\r").replace("\r", "\r\n")

func _picture_left(entry: Rr3PressRow) -> int:
	if entry.kind == Rr3PressRow.Kind.CONTINUATION:
		return rows[entry.owner].left
	return entry.left

func _continuation_shift(row: int) -> int:
	if rows[row].kind != Rr3PressRow.Kind.CONTINUATION:
		return 0
	return (rows[row].owner - row) * ROW_HEIGHT

func _clear_rows() -> void:
	rows.clear()
	for ii in ROW_COUNT:
		rows.append(Rr3PressRow.new())

func _put(row: int, kind: Rr3PressRow.Kind) -> Rr3PressRow:
	var entry = Rr3PressRow.new()
	entry.kind = kind
	entry.owner = row
	rows[row] = entry
	return entry

func _put_text(row: int, text: String) -> void:
	_put(row, Rr3PressRow.Kind.TEXT).text = text

func _put_story(first_row: int, story_text: String) -> void:
	var lines = self.wrap(story_text)
	for ii in mini(lines.size(), ROW_COUNT - first_row):
		_put_text(first_row + ii, lines[ii])

func _put_picture(row: int, picture: Picture, left: int) -> void:
	var size: Vector2i = _picture_sizes[picture]
	var resolved_left = (PAGE_WIDTH - size.x) / 2 if left == CENTERED else left
	var covered = maxi(1, size.y / ROW_HEIGHT)
	for ii in mini(covered, ROW_COUNT - row):
		var entry = _put(row + ii, Rr3PressRow.Kind.PICTURE if ii == 0 else Rr3PressRow.Kind.CONTINUATION)
		entry.picture = picture
		entry.left = resolved_left
		entry.owner = row
