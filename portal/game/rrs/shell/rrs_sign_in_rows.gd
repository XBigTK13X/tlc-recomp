class_name RrsSignInRows
extends Node2D

const THOUSAND = 1000

var font: TlcBitmapFont = null
var row_rects: Array[Rect2i] = []
var name_left = 0
var highlight: TlcInkRect = null
var labels: Array[TlcTextLabel] = []
var rank_actors: Array[TlcActor] = []

static func create(row_font: TlcBitmapFont, rects: Array[Rect2i], names_left: int, ranks: Array[TlcActor]) -> RrsSignInRows:
	var rows = RrsSignInRows.new()
	rows.font = row_font
	rows.row_rects = rects
	rows.name_left = names_left
	rows.rank_actors = ranks
	return rows

static func points_text(points: int, limit: int) -> String:
	var shown = clampi(points, 0, limit)
	if shown < THOUSAND:
		return str(shown)
	return "%d,%03d" % [shown / THOUSAND, shown % THOUSAND]

func _init() -> void:
	name = "SignInRows"
	use_parent_material = true

func baseline(row: int) -> int:
	return row_rects[row].end.y - RrsAssets.SIGN_IN_BASELINE_RISE

func show_roster(roster: RrsSignInRoster, details: Callable) -> void:
	_clear()
	var visible_names = roster.visible_names()
	for row in row_rects.size():
		var index = roster.top + row
		var detail: Dictionary = {}
		if row < visible_names.size():
			if index == roster.selected:
				_show_highlight(row)
			_add_label(visible_names[row], RrsAssets.SIGN_IN_NAME_INK, Vector2i(name_left, baseline(row)))
			if index == roster.selected and roster.typed != "":
				_add_label(roster.typed, RrsAssets.SIGN_IN_TYPED_INK, Vector2i(name_left, baseline(row)))
			if index != roster.pending_index:
				detail = details.call(visible_names[row])
		_show_detail(row, detail)

func label_entries() -> Array:
	return labels.map(func(label): return {"text": label.text, "ink": label.ink, "position": label.anchor_point})

func _show_detail(row: int, detail: Dictionary) -> void:
	var actor = rank_actors[row]
	if detail.is_empty():
		actor.hide_actor()
		return
	actor.show_event(int(detail.rank) + RrsAssets.SIGN_IN_FIRST_RANK_EVENT)
	_add_label(detail.points, RrsAssets.SIGN_IN_NAME_INK, Vector2i(RrsAssets.SIGN_IN_POINTS_RIGHT - font.measure(detail.points), baseline(row)))
	_add_label(detail.rank_name, RrsAssets.SIGN_IN_NAME_INK, Vector2i(RrsAssets.SIGN_IN_RANK_NAME_LEFT, baseline(row)))

func _show_highlight(row: int) -> void:
	highlight = TlcInkRect.create(row_rects[row], RrsAssets.SIGN_IN_HIGHLIGHT_INK, true)
	add_child(highlight)
	move_child(highlight, 0)

func _add_label(text: String, ink: int, point: Vector2i) -> void:
	var label = TlcTextLabel.create(font, text, ink, point)
	labels.append(label)
	add_child(label)

func _clear() -> void:
	if highlight != null:
		highlight.free()
		highlight = null
	for label in labels:
		label.free()
	labels.clear()
