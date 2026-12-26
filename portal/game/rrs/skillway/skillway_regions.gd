class_name RrsSkillwayRegions
extends RefCounted

const SCREEN_WIDTH = 640
const SCREEN_HEIGHT = 480
const NO_LIMIT_LEFT = -10000
const NO_LIMIT_RIGHT = 9999

var rows: Array = []
var limit_left = NO_LIMIT_LEFT
var limit_right = NO_LIMIT_RIGHT

func _init(picture_regions: Array = []) -> void:
	rows = picture_regions
	for row in rows:
		var rectangle: Rect2i = row.rectangle
		var number = int(row.number)
		if number == RrsAssets.SKILLWAY_REGION_WALL_LEFT:
			limit_left = rectangle.end.x
		elif number == RrsAssets.SKILLWAY_REGION_WALL_RIGHT:
			limit_right = rectangle.position.x
		elif number == RrsAssets.SKILLWAY_REGION_WALL_MIDDLE:
			limit_right = rectangle.position.x
			limit_left = rectangle.end.x

func matching_rows(number: int) -> Array:
	var wanted = [number]
	if number == RrsAssets.SKILLWAY_REGION_BOX_SECOND:
		wanted.append(RrsAssets.SKILLWAY_REGION_BOX_TROLLEY)
	var result = []
	for row in rows:
		if wanted.has(int(row.number)):
			result.append(row)
	return result

func has(number: int) -> bool:
	return not matching_rows(number).is_empty()

func find(number: int, sam: Rect2i, faces_left: bool) -> Dictionary:
	var candidates = matching_rows(number)
	if candidates.is_empty():
		return {}
	for row in candidates:
		if RrsSkillwayRules.overlaps(sam, row.rectangle):
			return _result(row, true)
	var best = candidates[0]
	var best_distance = _distance(lengthen(best.rectangle), sam, faces_left)
	for row in candidates:
		var distance = _distance(lengthen(row.rectangle), sam, faces_left)
		if distance < best_distance:
			best = row
			best_distance = distance
	return _result(best, false)

func touching(number: int, sam: Rect2i) -> bool:
	for row in matching_rows(number):
		if RrsSkillwayRules.overlaps(sam, row.rectangle):
			return true
	return false

func rectangle_of(number: int, sam: Rect2i, faces_left: bool) -> Rect2i:
	var found = find(number, sam, faces_left)
	if found.is_empty():
		return Rect2i()
	return found.rectangle

func _result(row: Dictionary, overlapping: bool) -> Dictionary:
	return {
		"number": int(row.number),
		"stored": row.rectangle,
		"rectangle": lengthen(row.rectangle),
		"overlaps": overlapping,
	}

func _distance(rectangle: Rect2i, sam: Rect2i, faces_left: bool) -> int:
	if faces_left:
		return absi(rectangle.end.x - sam.position.x)
	return absi(rectangle.position.x - sam.end.x)

static func lengthen(rectangle: Rect2i) -> Rect2i:
	var left = rectangle.position.x
	var top = rectangle.position.y
	var right = rectangle.end.x
	var bottom = rectangle.end.y
	if top < 0:
		top -= SCREEN_HEIGHT
	if bottom > SCREEN_HEIGHT:
		bottom += SCREEN_HEIGHT
	if left < 0:
		left -= SCREEN_WIDTH
	if right > SCREEN_WIDTH:
		right += SCREEN_WIDTH
	return Rect2i(left, top, right - left, bottom - top)
