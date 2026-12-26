class_name RrsRunwayBoard
extends RefCounted

const FIRST_EVENT = 1
const RECT_EVENT = 19

var roads: Array = []
var objects: Array[TlcActor] = []
var bursts: Array[TlcActor] = []
var lives: Array[TlcActor] = []
var _screen: RrsScreen = null
var _pictures: Array = []
var _sheet_keys: Array[String] = []

static func create(screen: RrsScreen, road_key: String, pictures: Array) -> RrsRunwayBoard:
	var board = RrsRunwayBoard.new()
	board._screen = screen
	board._pictures = pictures
	board._build_road(road_key)
	board._build_slots()
	board._build_lives()
	return board

func show_road(event_index: int) -> void:
	for ii in roads.size():
		for half in roads[ii]:
			half.visible = ii <= event_index

func show_objects(slots: Array[RrsRunwayObject]) -> void:
	for slot in slots.size():
		var object = slots[slot]
		var is_whole = object != null and object.burst_event == 0
		objects[slot].visible = is_whole
		bursts[slot].visible = object != null and not is_whole
		if is_whole:
			_show_object(slot, object)
		elif object != null:
			_show_burst(slot, object)

func show_lives(count: int) -> void:
	for ii in lives.size():
		lives[ii].visible = ii >= lives.size() - count

func object_rectangle(slot: int) -> Rect2i:
	var actor = objects[slot]
	if actor.drawn_cels.is_empty():
		return Rect2i()
	var cel: Dictionary = actor.drawn_cels.back()
	return Rect2i(cel.position, actor.sheet.cel_size(cel.cel))

func _build_road(road_key: String) -> void:
	for ii in RrsAssets.RUNWAY_ROAD_EVENT_COUNT:
		var halves = []
		for is_right in [false, true]:
			var half = _screen.create_actor(road_key, RrsAssets.RUNWAY_ROAD_LAYER + ii)
			half.mirrored = is_right
			half.set_base_position(Vector2i(RrsRunwayRules.SCREEN_WIDTH if is_right else 0, 0))
			half.show_event(ii)
			half.visible = false
			halves.append(half)
		roads.append(halves)

func _build_slots() -> void:
	for slot in RrsRunwayCourse.SLOT_COUNT:
		var actor = _screen.create_actor(str(_pictures[0].lanes[0].sheet), RrsAssets.RUNWAY_PASSED_LAYER + slot)
		actor.visible = false
		objects.append(actor)
		_sheet_keys.append("")
		var burst = _screen.create_actor(RrsAssets.RUNWAY_BURST_SHEET, RrsAssets.RUNWAY_BURST_LAYER)
		burst.visible = false
		bursts.append(burst)

func _build_lives() -> void:
	for corner in RrsAssets.RUNWAY_LIFE_CORNERS:
		var life = _screen.create_actor(RrsAssets.RUNWAY_LIFE_SHEET, RrsAssets.RUNWAY_SAM_LAYER)
		life.show_event(FIRST_EVENT)
		life.place_corner(corner)
		lives.append(life)

func _show_object(slot: int, object: RrsRunwayObject) -> void:
	var actor = objects[slot]
	var is_right = object.lane == RrsRunwayRunner.RIGHTMOST_LANE
	var drawn: Dictionary = _pictures[object.picture].lanes[0 if is_right else object.lane]
	if _sheet_keys[slot] != str(drawn.sheet):
		_sheet_keys[slot] = str(drawn.sheet)
		actor.load_sheet(_screen.stage.pack.sheet(_sheet_keys[slot]))
	var corner = Vector2i(int(drawn.corner[0]), int(drawn.corner[1]))
	if is_right:
		corner.x = RrsRunwayRules.SCREEN_WIDTH - corner.x
	actor.mirrored = is_right
	actor.set_base_position(corner)
	actor.layer = (RrsAssets.RUNWAY_FRONT_LAYER if object.is_in_front() else RrsAssets.RUNWAY_PASSED_LAYER) + slot
	actor.show_event(object.event)

func _show_burst(slot: int, object: RrsRunwayObject) -> void:
	var burst = bursts[slot]
	if object.burst_event == FIRST_EVENT:
		objects[slot].show_event(RECT_EVENT)
		var rectangle = object_rectangle(slot)
		var reference: TlcAnimationEvent = burst.current_track()[FIRST_EVENT]
		var corner = rectangle.position + rectangle.size / 2 - RrsAssets.RUNWAY_BURST_SHIFT
		burst.set_base_position(corner - Vector2i(reference.offset_x, reference.offset_y))
	burst.show_event(object.burst_event)
