class_name RrkGetYourBearingsRules
extends RefCounted

const Outcome = RrkGetYourBearingsAnswer.Outcome

const LAST_LEVEL = 4
const COUNTERS_PER_LEVEL = 3
const FULL_COUNTER = 12
const BONUS_CEL = 6
const LAST_LANDMARK_LEVEL = 2
const CENTER_CELL = Vector2i(3, 3)
const COLUMN_WIDTH = 55
const TILE_DROP = 5
const CLOCK_SHIFT = Vector2i(3, 2)
const DRAWN_LANDMARKS = {
	1: {1: Vector2i(2, 2), 2: Vector2i(4, 2), 3: Vector2i(2, 4), 4: Vector2i(4, 4)},
	2: {1: Vector2i(2, 3), 2: Vector2i(4, 3)},
}
const CLUE_LANDMARKS = {
	1: {1: Vector2i(2, 2), 2: Vector2i(4, 2), 3: Vector2i(2, 4), 4: Vector2i(4, 4)},
	2: {1: Vector2i(2, 3), 2: Vector2i(4, 3), 3: Vector2i(2, 4), 4: Vector2i(4, 4)},
}
const FIRST_MISS_SUFFIXES = {1: "10", 2: "11", 3: "12", 4: "13"}
const LATER_MISS_SUFFIXES = {1: "10", 2: "12", 3: "11", 4: "13"}
const POSES = {"u": "Up", "d": "Down", "l": "Left", "r": "Right"}
const DEMO_END_STEPS = {1: 1, 2: 6, 3: 7, 4: 1}
const PICTURE_POINTS: Array[Vector2i] = [
	Vector2i(513, 324), Vector2i(484, 318), Vector2i(484, 318), Vector2i(525, 343),
	Vector2i(482, 343), Vector2i(482, 343), Vector2i(519, 329), Vector2i(515, 370),
	Vector2i(494, 367), Vector2i(494, 367), Vector2i(513, 375), Vector2i(481, 346),
	Vector2i(481, 346),
]

var _random: RandomNumberGenerator = null
var _tables: Dictionary = {}

func _init(random: RandomNumberGenerator, tables: Dictionary) -> void:
	_random = random
	_tables = tables

static func level_for(counter: int) -> int:
	return clampi(floori(float(counter) / COUNTERS_PER_LEVEL) + 1, 1, LAST_LEVEL)

static func grid_size(level: int) -> int:
	return 5 if level <= LAST_LANDMARK_LEVEL else 6

static func tile_point(level: int, cell: Vector2i) -> Vector2i:
	var left = 110 if level <= LAST_LANDMARK_LEVEL else 85
	var row_height = 50 if level <= LAST_LANDMARK_LEVEL else 48
	return Vector2i(left + COLUMN_WIDTH * cell.x, row_height * cell.y + TILE_DROP)

static func clock_point(level: int, cell: Vector2i) -> Vector2i:
	return tile_point(level, cell) + CLOCK_SHIFT

static func landmarks(level: int) -> Dictionary:
	return DRAWN_LANDMARKS.get(level, {})

static func landmark_cell(level: int, number: int) -> Vector2i:
	return CLUE_LANDMARKS.get(level, {}).get(number, Vector2i.ZERO)

static func is_hideable(level: int, cell: Vector2i) -> bool:
	if not _is_on_grid(level, cell) or landmarks(level).values().has(cell):
		return false
	return level > LAST_LANDMARK_LEVEL or cell != CENTER_CELL

func deal(level: int) -> RrkGetYourBearingsRound:
	var size = grid_size(level)
	var round = RrkGetYourBearingsRound.new()
	round.level = level
	while not is_hideable(level, round.hiding):
		round.hiding = Vector2i(_random.randi_range(1, size), _random.randi_range(1, size))
	var record: Array = _tables["levels"][level - 1]["cells"][(round.hiding.y - 1) * size + round.hiding.x - 1]
	for pair in record:
		var kind_entry: Array = _tables["clue_kinds"][int(pair[1])]
		round.clues.append(RrkGetYourBearingsClue.new(int(pair[0]), int(kind_entry[0]), str(kind_entry[1])))
	return round

func current_clue(round: RrkGetYourBearingsRound) -> RrkGetYourBearingsClue:
	return round.clues[round.clue_index]

func advance_clue(round: RrkGetYourBearingsRound) -> void:
	round.clue_index = (round.clue_index + 1) % round.clues.size()

static func pose_for(level: int, letter: String) -> String:
	if level >= LAST_LEVEL:
		return "None"
	return POSES.get(letter, "None")

static func highlight_cells(level: int, kind: int) -> Array[Vector2i]:
	if kind >= 1 and kind <= 4:
		var landmark: Array[Vector2i] = [landmark_cell(level, kind)]
		return landmark
	if kind >= 11 and kind <= 16:
		return _lines(level, [kind - 10], [])
	if kind >= 21 and kind <= 26:
		return _lines(level, [], [kind - 20])
	if kind >= 31 and kind <= 34:
		return _lines(level, [kind - 30, kind - 28], [])
	if kind >= 41 and kind <= 44:
		return _lines(level, [], [kind - 40, kind - 38])
	return []

func click(round: RrkGetYourBearingsRound, cell: Vector2i) -> RrkGetYourBearingsAnswer:
	if not _is_on_grid(round.level, cell) or round.dead.has(cell):
		return RrkGetYourBearingsAnswer.new()
	if cell == round.hiding:
		return RrkGetYourBearingsAnswer.new(Outcome.FOUND)
	round.misses += 1
	var landmark = landmarks(round.level).find_key(cell)
	if landmark != null:
		return _landmark_answer(round, landmark)
	round.dead.append(cell)
	if round.level <= LAST_LANDMARK_LEVEL and round.misses >= 2:
		round.misses = 0
		var narrowed = _narrowed_cells(round, cell)
		if not narrowed.is_empty():
			return RrkGetYourBearingsAnswer.new(Outcome.NARROW, narrowed)
	advance_clue(round)
	return RrkGetYourBearingsAnswer.new(Outcome.NEXT_CLUE)

static func demo_cells(level: int, step: int) -> Array[Vector2i]:
	if step < 1 or demo_done(level, step):
		return []
	if level == 2:
		return _lines(level, [step], [])
	if level == 3:
		return _lines(level, [], [step])
	return []

static func demo_done(level: int, step: int) -> bool:
	return step >= DEMO_END_STEPS[level]

static func demo_start(level: int) -> int:
	return -1 if level == 3 else 0

static func reward_cel(counter: int, bonus_crossing: bool) -> int:
	if bonus_crossing:
		return BONUS_CEL
	return counter - 1 if counter <= BONUS_CEL else counter

static func picture_point(cel: int) -> Vector2i:
	return PICTURE_POINTS[cel]

static func resting_cel(counter: int) -> int:
	if counter % COUNTERS_PER_LEVEL == 0 or counter > FULL_COUNTER:
		return -1
	return reward_cel(counter, false)

static func _is_on_grid(level: int, cell: Vector2i) -> bool:
	var size = grid_size(level)
	return cell.x >= 1 and cell.x <= size and cell.y >= 1 and cell.y <= size

static func _lines(level: int, rows: Array, columns: Array) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var size = grid_size(level)
	for row in range(1, size + 1):
		for column in range(1, size + 1):
			if rows.has(row) or columns.has(column):
				cells.append(Vector2i(column, row))
	return cells

func _landmark_answer(round: RrkGetYourBearingsRound, landmark: int) -> RrkGetYourBearingsAnswer:
	var cells: Array[Vector2i] = [landmarks(round.level)[landmark]]
	var answer = RrkGetYourBearingsAnswer.new(Outcome.LANDMARK, cells)
	answer.landmark = landmark
	answer.sound_suffix = FIRST_MISS_SUFFIXES[landmark] if round.misses == 1 else LATER_MISS_SUFFIXES[landmark]
	round.misses -= 1
	return answer

func _narrowed_cells(round: RrkGetYourBearingsRound, cell: Vector2i) -> Array[Vector2i]:
	var clue = current_clue(round)
	if clue.kind < 1 or clue.kind > 4:
		return []
	var level = round.level
	var reference = landmark_cell(level, clue.kind)
	var size = grid_size(level)
	var distance = (cell - reference).abs()
	match clue.letter:
		"u":
			if cell.y > reference.y:
				return _lines(level, range(1, reference.y), [])
		"d":
			if cell.y < reference.y:
				return _lines(level, range(reference.y + 1, size + 1), [])
		"l":
			if cell.x > reference.x:
				return _lines(level, [], range(1, reference.x))
		"r":
			if cell.x < reference.x:
				return _lines(level, [], range(reference.x + 1, size + 1))
		"c":
			if level == 1 and maxi(distance.x, distance.y) > 1:
				return _neighbors(level, reference)
		"n":
			if level == 1 and maxi(distance.x, distance.y) <= 2:
				var far_row = size if reference.y == 2 else 1
				var far_column = size if reference.x == 2 else 1
				return _lines(level, [far_row], [far_column])
	return []

static func _neighbors(level: int, center: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for row in range(center.y - 1, center.y + 2):
		for column in range(center.x - 1, center.x + 2):
			var cell = Vector2i(column, row)
			if cell != center and _is_on_grid(level, cell):
				cells.append(cell)
	return cells
