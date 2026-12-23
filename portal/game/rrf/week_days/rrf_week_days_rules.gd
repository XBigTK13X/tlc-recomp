class_name RrfWeekDaysRules
extends RefCounted

enum Verdict { NONE, RIGHT, WRONG }

const FIELD_ROWS = "rows"
const FIELD_THRESHOLD = "solved_for_class_two"
const DAY_COUNT = 7
const NO_DAY = -1
const NO_SPOT = -1
const ROW_SITE = "week_days_row"
const SWAP_COUNT = 32
const SWIM_PACE = 10
const SETTLE_PACE = 2
const TURNING_DEPTH = 230
const SWIM_STOP_SHORT = 8
const FRONT_FRAME = 4
const RIGHT_FRAME = 0
const LEFT_FRAME = 7

var _table: Dictionary = {}
var _random_pick: RrfRandomPick = null
var _random: RandomNumberGenerator = null
var _entries: Array[int] = []
var _placed: Array[int] = []
var _under: Array[int] = []

static func create(table: Dictionary, random_pick: RrfRandomPick, random: RandomNumberGenerator) -> RrfWeekDaysRules:
	var rules = RrfWeekDaysRules.new()
	rules._table = table
	rules._random_pick = random_pick
	rules._random = random
	return rules

static func day_class(solved: int, threshold: int) -> int:
	return 1 if solved < threshold else 2

static func swim_steps(start: Vector2i, goal: Vector2i) -> Array:
	var steps: Array = []
	var position = start
	var frame = FRONT_FRAME
	var goes_left = false
	var turning_depth_reached = false
	while not turning_depth_reached:
		position.y = mini(position.y + SWIM_PACE, TURNING_DEPTH)
		turning_depth_reached = position.y >= TURNING_DEPTH
		steps.append({"position": position, "frame": frame})
	goes_left = goal.x < position.x
	var side_frame = LEFT_FRAME if goes_left else RIGHT_FRAME
	var turn = 1 if goes_left else -1
	while frame != side_frame:
		frame += turn
		steps.append({"position": position, "frame": frame})
	var stop = goal.x - SWIM_STOP_SHORT
	var has_stopped = false
	while not has_stopped:
		position.x = maxi(position.x - SWIM_PACE, stop) if goes_left else mini(position.x + SWIM_PACE, stop)
		has_stopped = position.x == stop
		steps.append({"position": position, "frame": frame})
	while frame != FRONT_FRAME:
		frame -= turn
		steps.append({"position": position, "frame": frame})
	var has_landed = false
	while not has_landed:
		position.y = mini(position.y + SWIM_PACE, goal.y)
		has_landed = position.y >= goal.y
		steps.append({"position": position, "frame": frame})
	while frame != RIGHT_FRAME:
		position.x += SETTLE_PACE
		frame -= 1
		steps.append({"position": position, "frame": frame})
	return steps

func deal(solved: int) -> void:
	var rows: Array = _table[FIELD_ROWS][day_class(solved, int(_table[FIELD_THRESHOLD])) - 1]
	var row: Array = rows[_random_pick.pick(ROW_SITE, rows.size())]
	_entries.assign(row.map(func(day): return int(day)))
	for ii in SWAP_COUNT:
		var first = _random.randi_range(0, _entries.size() - 1)
		var second = _random.randi_range(0, _entries.size() - 1)
		var held = _entries[first]
		_entries[first] = _entries[second]
		_entries[second] = held
	_placed.assign(range(DAY_COUNT).filter(func(day): return not _entries.has(day)))
	_under.clear()

func missing_days() -> Array[int]:
	var days: Array[int] = []
	days.assign(_entries.filter(func(day): return day != NO_DAY))
	return days

func spot_of(day: int) -> int:
	return NO_SPOT if is_placed(day) else _entries.find(day)

func is_placed(day: int) -> bool:
	return _placed.has(day)

func is_under(day: int) -> bool:
	return _under.has(day)

func next_day() -> int:
	for day in DAY_COUNT:
		if not is_placed(day):
			return day
	return NO_DAY

func can_press(day: int) -> bool:
	return _entries.has(day) and day != NO_DAY and not is_placed(day) and not is_under(day)

func press(day: int) -> Verdict:
	if not can_press(day):
		return Verdict.NONE
	if day == next_day():
		return Verdict.RIGHT
	_under.append(day)
	return Verdict.WRONG

func surface() -> Array[int]:
	var days = _under.duplicate()
	_under.clear()
	return days

func place(day: int) -> void:
	if not is_placed(day):
		_placed.append(day)

func is_complete() -> bool:
	return next_day() == NO_DAY
