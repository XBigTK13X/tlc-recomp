class_name RrsSkillwayFigure
extends RefCounted

const STAND_SIZE = Vector2i(84, 161)
const REFERENCE_EVENT = 1
const FIRST_EVENT = 2
const CODE_PAUSE = -4
const CODE_COMMAND = -500
const CODE_CROUCH = -505
const CODE_CONTINUE = -507

var tracks: Dictionary
var sheet = 0
var event = REFERENCE_EVENT
var corner = Vector2i.ZERO
var faces_left = false
var ready = true
var fresh = false
var shown = Rect2i()
var started_from = Vector2i.ZERO
var ended_sheet = 0
var down_held = false
var skip_fresh_once = false
var command_handler: Callable
var handoff_handler: Callable
var last_event = REFERENCE_EVENT

func _init(track_data: Dictionary) -> void:
	tracks = track_data

func bounds() -> Rect2i:
	return shown

func is_standing() -> bool:
	return sheet == 0

func standing_rectangle() -> Rect2i:
	return Rect2i(corner, STAND_SIZE)

func stand_at(position: Vector2i, left: bool) -> void:
	corner = position
	faces_left = left
	sheet = 0
	ready = true
	fresh = false
	shown = standing_rectangle()

func turn(left: bool) -> void:
	faces_left = left
	if sheet == 0:
		shown = standing_rectangle()
	else:
		shown = rect_of(last_event)

func shift(delta: Vector2i) -> void:
	corner += delta
	started_from += delta
	shown.position += delta

func front_to(edge: int) -> void:
	if edge == 0:
		stand_from_move()
		return
	var stand_x = edge if faces_left else edge - STAND_SIZE.x
	var old_sheet = sheet
	stand_at(Vector2i(stand_x, corner.y), faces_left)
	ended_sheet = old_sheet

func stand_from_move(height: Variant = null) -> void:
	if sheet == 0 and height == null:
		return
	var stand_x = shown.position.x
	if not faces_left and stand_x < started_from.x:
		stand_x = shown.end.x - STAND_SIZE.x
	var stand_y = started_from.y if height == null else int(height)
	var old_sheet = sheet
	stand_at(Vector2i(stand_x, stand_y), faces_left)
	ended_sheet = old_sheet

func start(sheet_id: int, place: Variant = null) -> void:
	if place != null:
		corner = place
	sheet = sheet_id
	started_from = corner
	ready = false
	fresh = false
	event = REFERENCE_EVENT
	last_event = REFERENCE_EVENT
	shown = rect_of(REFERENCE_EVENT)
	event = FIRST_EVENT
	_process()
	if sheet == sheet_id:
		fresh = not skip_fresh_once
	skip_fresh_once = false

func step() -> void:
	ended_sheet = 0
	if sheet == 0:
		return
	if fresh:
		fresh = false
		return
	event += 1
	_process()

func rect_of(index: int) -> Rect2i:
	var data = tracks.get(sheet)
	if data == null or index >= data.events.size() or index < 0:
		return shown
	var events: Array = data.events
	var current = events[index]
	if current.cel < 0:
		return shown
	var sizes: Array = data.sizes
	var reference = events[REFERENCE_EVENT]
	var size: Vector2i = sizes[current.cel]
	var delta_x = current.x - reference.x
	var delta_y = current.y - reference.y
	var top = corner.y + delta_y
	if faces_left:
		var reference_size: Vector2i = sizes[reference.cel]
		var right = corner.x + reference_size.x - delta_x
		return Rect2i(right - size.x, top, size.x, size.y)
	return Rect2i(corner.x + delta_x, top, size.x, size.y)

func _show(index: int) -> void:
	event = index
	last_event = index
	shown = rect_of(index)

func _is_cel(index: int) -> bool:
	var events: Array = tracks[sheet].events
	return index >= 0 and index < events.size() and events[index].cel >= 0

func _process() -> void:
	while sheet != 0:
		var events: Array = tracks[sheet].events
		if event >= events.size():
			_show(REFERENCE_EVENT)
			stand_from_move()
			return
		var current = events[event]
		var code: int = current.cel
		if code >= 0:
			_show(event)
			return
		if code == CODE_PAUSE:
			_show(event + 1)
			stand_from_move(shown.position.y)
			return
		if code == CODE_COMMAND:
			if current.x == RrsAssets.SKILLWAY_COMMAND_HANDOFF:
				_hand_off(current.y)
				return
			var jump = 0
			if command_handler.is_valid():
				jump = command_handler.call(current.x, current.y)
			event += jump if jump > 0 else 1
			continue
		if code == CODE_CROUCH:
			var target = current.x if down_held else current.y
			var stay = event
			_show(target)
			if down_held:
				event = stay
			return
		if code == CODE_CONTINUE:
			_continue_at(current.x)
			return
		_show(REFERENCE_EVENT)
		stand_from_move()
		return

func _continue_at(target: int) -> void:
	var came_from = last_event
	var anchor = shown.position
	var delta = anchor - rect_of(target).position
	corner += delta
	if target + 1 == came_from:
		ready = true
	_show(target)
	if _is_cel(target + 1):
		_show(target + 1)

func _hand_off(next_sheet: int) -> void:
	var target = next_sheet
	if handoff_handler.is_valid():
		target = handoff_handler.call(sheet, next_sheet)
	var next_corner = _first_cel_after(event).position
	if target == 0:
		stand_from_move()
		return
	if target == RrsAssets.SKILLWAY_STANDING_SHEET:
		var height = started_from.y
		var old_sheet = sheet
		stand_at(Vector2i(next_corner.x, height), faces_left)
		ended_sheet = old_sheet
		return
	start(target, next_corner)

func next_rest_rectangle() -> Rect2i:
	return _first_cel_after(event)

func _first_cel_after(index: int) -> Rect2i:
	var events: Array = tracks[sheet].events
	for position_index in range(index + 1, events.size()):
		if events[position_index].cel >= 0:
			return rect_of(position_index)
	return shown
