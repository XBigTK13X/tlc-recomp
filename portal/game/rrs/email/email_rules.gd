class_name RrsEmailRules
extends RefCounted

const LEVEL_COUNT = 3
const ACTIVITIES_PER_LEVEL = 4
const LETTER_AREA = Rect2i(0, 0, 427, 480)
const FLIGHT_DIVISOR = 4
const BONUS_POINTS = 200

static func level_for(activity: int) -> int:
	return clampi(activity / ACTIVITIES_PER_LEVEL, 0, LEVEL_COUNT - 1)

static func is_on_letter(point: Vector2i) -> bool:
	return LETTER_AREA.has_point(point)

static func nearest_blank(point: Vector2i, centres: Array) -> int:
	var nearest = -1
	var nearest_distance = 0
	for ii in centres.size():
		var distance = point.distance_squared_to(centres[ii])
		if nearest < 0 or distance <= nearest_distance:
			nearest = ii
			nearest_distance = distance
	return nearest

static func turned(word: int, step: int, count: int) -> int:
	return posmod(word + step, count)

static func next_entry(last: int, count: int) -> int:
	var following = last + 1
	return following if following < count else 0

static func flight_step(from: Vector2i, to: Vector2i) -> Vector2i:
	return (to - from) / FLIGHT_DIVISOR

static func bonus(mistakes: int) -> int:
	return BONUS_POINTS if mistakes == 0 else 0
