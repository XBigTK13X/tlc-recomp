class_name RrfSignInRows
extends Node2D

var bars: Array[TlcInkRect] = []
var view: TlcRosterView = null

static func row_rect(row: int) -> Rect2i:
	var rect = RrfAssets.SIGN_IN_ROW_RECT
	rect.position.y += row * rect.size.y
	return rect

static func create(font: TlcBitmapFont, row_count: int) -> RrfSignInRows:
	var rows = RrfSignInRows.new()
	for row in row_count:
		var bar = TlcInkRect.create(row_rect(row), RrfAssets.SIGN_IN_ROW_INK, true)
		rows.bars.append(bar)
		rows.add_child(bar)
	var style = TlcRosterView.Style.new()
	style.bar = RrfAssets.SIGN_IN_ROW_RECT
	style.bar_ink = RrfAssets.SIGN_IN_HIGHLIGHT_INK
	style.text_origin = RrfAssets.SIGN_IN_ROW_RECT.position + RrfAssets.SIGN_IN_TEXT_OFFSET + Vector2i(0, font.ascent())
	style.row_stride = RrfAssets.SIGN_IN_ROW_RECT.size.y
	style.row_ink = RrfAssets.SIGN_IN_NAME_INK
	style.typed_ink = RrfAssets.SIGN_IN_TYPED_INK
	style.completion_ink = RrfAssets.SIGN_IN_NAME_INK
	rows.view = TlcRosterView.create(font, style)
	rows.add_child(rows.view)
	return rows

func _init() -> void:
	name = "SignInRows"
	use_parent_material = true
	z_index = RrfAssets.SIGN_IN_ROW_LAYER

func show_roster(roster: TlcSignInRoster) -> void:
	view.style.typed_ink = RrfAssets.SIGN_IN_NAME_INK if roster.has_pending() else RrfAssets.SIGN_IN_TYPED_INK
	_set_bar_ink(0, RrfAssets.SIGN_IN_HIGHLIGHT_INK if roster.is_empty() else RrfAssets.SIGN_IN_ROW_INK)
	view.show_roster(roster)

func bar_inks() -> Array:
	var inks = bars.map(func(bar): return bar.ink)
	if view.bar.visible:
		inks[int(view.bar.position.y - RrfAssets.SIGN_IN_ROW_RECT.position.y) / view.style.row_stride] = view.style.bar_ink
	return inks

func _set_bar_ink(row: int, ink: int) -> void:
	if bars[row].ink == ink:
		return
	bars[row].ink = ink
	bars[row].refresh()
