class_name RrsSkillwayProps
extends RefCounted

const LANDING_REACH_BELOW = 20
const RIDE_PLACES = {
	10300: Vector2i(1073, 49),
	10301: Vector2i(857, 74),
	10302: Vector2i(-266, 74),
}
const RIDE_RESUME_EVENTS = {10300: 6, 10301: 5, 10302: 5}

var tracks: Dictionary
var list: Array = []
var active: Dictionary = {}

func _init(track_data: Dictionary, picture_props: Array = []) -> void:
	tracks = track_data
	for row in picture_props:
		list.append({
			"row": row.get("row", list.size()),
			"number": int(row.number),
			"corner": row.corner,
			"rectangle": row.rectangle,
			"event": 1,
			"mirrored": false,
			"resting_event": 1,
		})

func has(number: int) -> bool:
	for prop in list:
		if prop.number == number:
			return true
	return false

func first_of(number: int) -> Dictionary:
	for prop in list:
		if prop.number == number:
			return prop
	return {}

func rectangle_of(prop: Dictionary) -> Rect2i:
	var data = tracks.get(prop.number)
	if data == null or prop.event >= data.events.size():
		return prop.rectangle
	var events: Array = data.events
	var current = events[prop.event]
	if current.cel < 0:
		return prop.rectangle
	var reference = events[1]
	var size: Vector2i = data.sizes[current.cel]
	var origin: Vector2i = prop.corner
	return Rect2i(origin.x + current.x - reference.x, origin.y + current.y - reference.y, size.x, size.y)

func find(asked: int, sam: Rect2i) -> Dictionary:
	var tiers = RrsAssets.SKILLWAY_PROP_TIERS.get(asked, [[asked]])
	for tier in tiers:
		var candidates = list.filter(func(prop): return tier.has(prop.number))
		if candidates.is_empty():
			continue
		for prop in candidates:
			if RrsSkillwayRules.overlaps(sam, rectangle_of(prop)):
				return prop
		var best = candidates[0]
		var best_distance = _center_distance(rectangle_of(best), sam)
		for prop in candidates:
			var distance = _center_distance(rectangle_of(prop), sam)
			if distance < best_distance:
				best = prop
				best_distance = distance
		return best
	return {}

func counts_for_landing(prop: Dictionary, sam: Rect2i) -> bool:
	if prop.is_empty():
		return false
	var reach = Rect2i(sam.position.x, sam.position.y, sam.size.x, sam.size.y + LANDING_REACH_BELOW)
	return RrsSkillwayRules.overlaps(reach, rectangle_of(prop))

func landing_sound(prop: Dictionary) -> String:
	return RrsAssets.SKILLWAY_LANDING_SOUNDS.get(prop.number, "")

func start(prop: Dictionary, mirrored: bool = false) -> void:
	prop.mirrored = mirrored
	prop.event = 1
	active = prop
	_show_next(prop)

func step() -> void:
	if active.is_empty():
		return
	_show_next(active)

func is_active() -> bool:
	return not active.is_empty()

func place_for_ride(riding: bool) -> void:
	for prop in list:
		if not RIDE_PLACES.has(prop.number):
			continue
		prop.corner = RIDE_PLACES[prop.number]
		prop.event = 1
		if riding:
			prop.event = RIDE_RESUME_EVENTS[prop.number]
			prop.resumed = true

func _show_next(prop: Dictionary) -> void:
	var data = tracks.get(prop.number)
	if data == null:
		_finish(prop)
		return
	var events: Array = data.events
	while true:
		prop.event += 1
		if prop.event >= events.size():
			_finish(prop)
			return
		var code: int = events[prop.event].cel
		if code >= 0:
			return
		if code == -4:
			prop.event += 1
			active = {}
			return
		if code == -1 or code == -2:
			_finish(prop)
			return

func _finish(prop: Dictionary) -> void:
	prop.event = 1
	prop.mirrored = false
	if is_same(active, prop):
		active = {}

func _center_distance(first: Rect2i, second: Rect2i) -> int:
	var delta = first.get_center() - second.get_center()
	return delta.x * delta.x + delta.y * delta.y
