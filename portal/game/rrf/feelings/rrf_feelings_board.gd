class_name RrfFeelingsBoard
extends RefCounted

const NO_FIGURE = -1
const TRACK = 0

var figures: Array[TlcActor] = []
var boxes: Array[Rect2i] = []
var removed: Array[bool] = []

static func create(screen: RrfOutsideScreen, rules: RrfFeelingsRules) -> RrfFeelingsBoard:
	var board = RrfFeelingsBoard.new()
	for figure in RrfFeelingsRules.FIGURE_COUNT:
		var actor = screen.create_actor(RrfAssets.FEELINGS_FIGURE_SHEETS[figure], RrfAssets.FEELINGS_FIGURE_LAYER)
		var feeling = rules.feeling_at(figure)
		actor.show_frame(TRACK, feeling)
		var cel = actor.sheet.frame_front_cel(TRACK, feeling)
		board.figures.append(actor)
		board.boxes.append(Rect2i(Vector2i(cel.offset_x, cel.offset_y), actor.sheet.cel_size(cel.code)))
		board.removed.append(false)
	return board

func figure_at(point: Vector2i) -> int:
	for figure in boxes.size():
		if not removed[figure] and boxes[figure].has_point(point):
			return figure
	return NO_FIGURE

func is_asker_at(point: Vector2i) -> bool:
	var has_point = func(area: Rect2i): return area.has_point(point)
	return RrfAssets.FEELINGS_ASKER_AREAS.any(has_point) and not RrfAssets.FEELINGS_ASKER_GAPS.any(has_point)

func remove(figure: int) -> void:
	removed[figure] = true
	figures[figure].hide_actor()
