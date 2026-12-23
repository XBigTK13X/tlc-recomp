class_name RrfWeekDaysWater
extends RefCounted

const RING_FRAME_COUNT = 6
const BUBBLE_FRAME_COUNT = 24
const PLACE_RING_COUNT = 2
const PLACE_RING_TOP_LAYER = 6
const START_SITE = "week_days_ring"

var waiting_rings: Dictionary = {}
var waiting_frames: Dictionary = {}
var place_rings: Array[TlcActor] = []
var bubbles: TlcActor = null
var counter = 0
var bubble_frame = 0
var _screen: RrfScreen = null
var _rules: RrfWeekDaysRules = null
var _board: RrfWeekDaysBoard = null

static func create(screen: RrfScreen, rules: RrfWeekDaysRules, board: RrfWeekDaysBoard) -> RrfWeekDaysWater:
	var water = RrfWeekDaysWater.new()
	water._screen = screen
	water._rules = rules
	water._board = board
	water._build()
	return water

func place_ring_frame(ring_index: int) -> int:
	return (counter + ring_index * RING_FRAME_COUNT / PLACE_RING_COUNT) % RING_FRAME_COUNT

func step() -> void:
	for day in waiting_frames:
		waiting_frames[day] = (waiting_frames[day] + 1) % RING_FRAME_COUNT
	counter = (counter + 1) % RING_FRAME_COUNT
	bubble_frame = (bubble_frame + 1) % BUBBLE_FRAME_COUNT
	refresh()

func refresh() -> void:
	for day in waiting_rings:
		if _rules.can_press(day) and day != _board.swimmer:
			waiting_rings[day].show_frame(0, waiting_frames[day])
		else:
			waiting_rings[day].hide_actor()
	var next_day = _rules.next_day()
	if next_day == RrfWeekDaysRules.NO_DAY:
		for actor in place_rings:
			actor.hide_actor()
		bubbles.hide_actor()
		return
	var position = _board.place_position(next_day)
	for ii in PLACE_RING_COUNT:
		var frame = place_ring_frame(ii)
		place_rings[ii].base_position = position
		place_rings[ii].layer = _screen.layer_base + PLACE_RING_TOP_LAYER - frame
		place_rings[ii].show_frame(0, frame)
	bubbles.base_position = position
	bubbles.show_frame(0, bubble_frame)

func _build() -> void:
	for day in _rules.missing_days():
		var ring = _screen.create_actor(RrfAssets.WEEK_DAYS_RING_SHEET, RrfAssets.WEEK_DAYS_RING_LAYER)
		ring.base_position = _board.spot_position(day)
		waiting_rings[day] = ring
		waiting_frames[day] = _screen.pick(START_SITE, RING_FRAME_COUNT)
	for ii in PLACE_RING_COUNT:
		place_rings.append(_screen.create_actor(RrfAssets.WEEK_DAYS_RING_SHEET, RrfAssets.WEEK_DAYS_RING_LAYER))
	bubbles = _screen.create_actor(RrfAssets.WEEK_DAYS_BUBBLE_SHEET, RrfAssets.WEEK_DAYS_BUBBLE_LAYER)
	refresh()
