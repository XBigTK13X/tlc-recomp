class_name RrsSkillwayRules
extends RefCounted

const SHEET_SIZE = 20
const FITTING_COUNT = 10
const WRONG_LIMIT = 5
const FULL_ROOM = 20
const REGION_FIRST = 100
const REGION_LAST = 499
const TILE_LEFT = 4
const TILE_RIGHT = 636
const REACH_BAND_ABOVE = 14
const REACH_BAND_BELOW = 16
const FITTING_POINTS = 20
const WRONG_POINTS = -10
const BONUS_PIECE_POINTS = 100
const ALL_FITTING_BONUS = 200

enum Placing { CENTERED = 1, LEFT = 2, RIGHT = 3, MIDDLE = 4 }

static func quota(tile_count: int) -> int:
	return tile_count * 25 / 100 + 1

static func fits(tile: int) -> bool:
	return tile >= 0 and tile < FITTING_COUNT

static func deal(tile_count: int, random: RandomNumberGenerator) -> Array[int]:
	return _deal(tile_count, func(pile: Array) -> int: return random.randi_range(0, pile.size() - 1))

static func deal_ordered(tile_count: int, order: Array) -> Array[int]:
	var cursor = [0]
	return _deal(tile_count, func(pile: Array) -> int:
		var wanted: int = order[cursor[0]] if cursor[0] < order.size() else pile[0]
		cursor[0] += 1
		return maxi(pile.find(wanted), 0))

static func _deal(tile_count: int, pick: Callable) -> Array[int]:
	var pile: Array = range(SHEET_SIZE)
	var slots: Array[int] = []
	var fitting_laid = 0
	var wrong_laid = 0
	var limit = quota(tile_count)
	for slot in tile_count:
		var laid = -1
		while not pile.is_empty():
			var index: int = pick.call(pile)
			var tile: int = pile[index]
			pile.remove_at(index)
			if not fits(tile):
				wrong_laid += 1
				laid = tile
				break
			if fitting_laid < limit or wrong_laid > WRONG_LIMIT or tile_count == FULL_ROOM:
				fitting_laid += 1
				laid = tile
				break
		slots.append(laid)
	return slots

static func fitting_count(slots: Array) -> int:
	var total = 0
	for tile in slots:
		if fits(tile):
			total += 1
	return total

static func slot_of(region: int) -> int:
	if region < REGION_FIRST or region > REGION_LAST:
		return -1
	return region % 100

static func placing_of(region: int) -> int:
	return region / 100

static func tile_position(region: int, rectangle: Rect2i, size: Vector2i) -> Vector2i:
	var left = rectangle.position.x
	var right = rectangle.end.x
	var top = rectangle.position.y
	var bottom = rectangle.end.y
	var horizontal = 0
	var vertical = bottom - size.y
	match placing_of(region):
		Placing.CENTERED:
			horizontal = (left + right - size.x) / 2
		Placing.LEFT:
			horizontal = left
		Placing.RIGHT:
			horizontal = right - size.x
		Placing.MIDDLE:
			horizontal = (left + right - size.x) / 2
			vertical = (top + bottom - size.y) / 2
	if horizontal + size.x > TILE_RIGHT:
		horizontal = TILE_RIGHT - size.x
	if horizontal < TILE_LEFT:
		horizontal = TILE_LEFT
	return Vector2i(horizontal, vertical)

static func hit_rectangle(region: int, region_rectangle: Rect2i, tile_rectangle: Rect2i) -> Rect2i:
	if placing_of(region) == Placing.MIDDLE:
		return region_rectangle
	return tile_rectangle

static func overlaps(first: Rect2i, second: Rect2i) -> bool:
	return first.position.x < second.end.x and second.position.x < first.end.x \
		and first.position.y < second.end.y and second.position.y < first.end.y

static func reach_rectangle(sam: Rect2i, event_y: int, faces_left: bool, reaches_right: bool) -> Rect2i:
	var half = sam.size.x / 2
	var left_half = Rect2i(sam.position.x, sam.position.y, half, sam.size.y)
	var right_half = Rect2i(sam.position.x + half, sam.position.y, sam.size.x - half, sam.size.y)
	if event_y <= 0:
		return left_half if faces_left else right_half
	var top = sam.position.y + event_y - REACH_BAND_ABOVE
	var height = REACH_BAND_ABOVE + REACH_BAND_BELOW
	var side = right_half if reaches_right else left_half
	return Rect2i(side.position.x, top, side.size.x, height)

static func bonus_catches(place: int) -> int:
	return clampi(place / 10, 0, 2)

static func bonus_sheet_index(place: int) -> int:
	return (place % 10) / 2

static func bonus_points(earned: int, wrong_count: int, possible: int) -> int:
	if earned - 10 * wrong_count == possible:
		return ALL_FITTING_BONUS
	return 0
