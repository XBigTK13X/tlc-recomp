class_name RrsRunwayFigure
extends RefCounted

const ENDING_SHEETS = {
	RrsRunwayEnding.Kind.FINISHED: RrsAssets.RUNWAY_FINISH_SHEET,
	RrsRunwayEnding.Kind.FALL: RrsAssets.RUNWAY_FALL_SHEET,
	RrsRunwayEnding.Kind.OUT_OF_LIVES: RrsAssets.RUNWAY_OUT_OF_LIVES_SHEET,
}

var actor: TlcActor = null
var _screen: RrsScreen = null
var _ending_sheet_key = ""

static func create(screen: RrsScreen) -> RrsRunwayFigure:
	var figure = RrsRunwayFigure.new()
	figure._screen = screen
	figure.actor = screen.create_actor(RrsAssets.RUNWAY_SAM_SHEET, RrsAssets.RUNWAY_SAM_LAYER)
	figure.show_running(1, RrsRunwayRunner.FIRST_EVENT)
	return figure

func show_running(lane: int, event: int) -> void:
	actor.move_to(RrsAssets.RUNWAY_SAM_CORNER + Vector2i((lane - 1) * RrsAssets.RUNWAY_LANE_WIDTH, 0))
	actor.show_event(event)

func begin_ending(kind: RrsRunwayEnding.Kind) -> void:
	_ending_sheet_key = ENDING_SHEETS[kind]

func show_ending(event: int) -> void:
	if actor.sheet.key != _ending_sheet_key:
		var base = actor.base_position
		actor.load_sheet(_screen.stage.pack.sheet(_ending_sheet_key))
		actor.set_base_position(base)
	actor.show_event(event)
