class_name RrkPlayfulPaintingRules
extends RefCounted

const PICTURE_COUNT = 10
const COLOR_COUNT = 18
const EFFECT_COUNT = 5
const BORDER_INDEX = 255
const NO_COLOR = 0
const NO_INDEX = -1
const RECORD_SIZE = 4

var picture = 0
var color = NO_COLOR
var fills: Array = []
var _rng: RandomNumberGenerator = null

static func create(saved_records: Array, rng: RandomNumberGenerator) -> RrkPlayfulPaintingRules:
	var rules = RrkPlayfulPaintingRules.new()
	rules._rng = rng
	rules.fills = cleaned(saved_records)
	return rules

static func cleaned(stored: Variant) -> Array:
	var records: Array = []
	if not stored is Array:
		return records
	for entry in stored:
		if not entry is Array or entry.size() != RECORD_SIZE:
			continue
		if not entry.all(func(value): return value is int or value is float):
			continue
		var record = [int(entry[0]), int(entry[1]), int(entry[2]), int(entry[3])]
		var point = Vector2i(record[1], record[2])
		if record[0] < 0 or record[0] >= PICTURE_COUNT or not RrkAssets.PAINT_COLOR_INDICES.has(record[3]):
			continue
		if Rect2i(Vector2i.ZERO, RrkAssets.PAINT_PRINT_RECT.size).has_point(point):
			records.append(record)
	return records

func select_color(number: int) -> int:
	var previous = color
	if number >= 1 and number <= COLOR_COUNT:
		color = number
	return previous

func fill_index() -> int:
	return NO_INDEX if color == NO_COLOR else RrkAssets.PAINT_COLOR_INDICES[color - 1]

func step_picture(step: int) -> int:
	picture = posmod(picture + step, PICTURE_COUNT)
	return picture

func record_fill(point: Vector2i, index: int, in_region: Callable) -> void:
	fills = fills.filter(func(record): return record[0] != picture or not in_region.call(Vector2i(record[1], record[2])))
	fills.append([picture, point.x, point.y, index])

func erase() -> void:
	fills = fills.filter(func(record): return record[0] != picture)

func fills_of(picture_number: int) -> Array:
	return fills.filter(func(record): return record[0] == picture_number)

func saved() -> Array:
	return fills.duplicate(true)

func next_effect() -> int:
	return _rng.randi_range(1, EFFECT_COUNT)
