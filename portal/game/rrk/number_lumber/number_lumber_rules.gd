class_name RrkNumberLumberRules
extends RefCounted

enum Check { FINISH, JUMP, REST, LOG, TURTLE, GRASS }
enum Reward { NONE, SUPPLY }

const LEVEL_COUNT = 4
const SUPPLIES_PER_LEVEL = 3
const FULL_COUNTER = 12
const LONG_LEVEL = 3
const SHORT_FINISH = 23
const LONG_FINISH = 32
const ROW_LAST_CELLS = [8, 16, 25]
const ROW_1_Y = 282
const ROW_2_Y = 196
const ROW_3_Y = 132
const ROW_4_Y = 87
const ROW_4_X = [457, 416, 376, 336, 296, 256, 216, 176]
const BUTTON_CHOICES = [
	[[1], [2], [3], [4]],
	[[1], [2], [3], [4], [5], [6]],
	[[1], [2, 3], [4], [5, 6]],
	[[1], [2, 3], [5, 6]],
]

var _random: RandomNumberGenerator = null
var _tables: Dictionary = {}
var _layout_index = 0
var _reward_next = false

func _init(random: RandomNumberGenerator, tables: Dictionary) -> void:
	_random = random
	_tables = tables

static func level_for(counter: int) -> int:
	@warning_ignore("integer_division")
	return mini(counter / SUPPLIES_PER_LEVEL + 1, LEVEL_COUNT)

static func cell_point(cell: int) -> Vector2i:
	if cell >= 1 and cell <= 7:
		return Vector2i(150 + 76 * (cell - 1), ROW_1_Y)
	if cell >= 9 and cell <= 15:
		return Vector2i(521 - 60 * (cell - 9), ROW_2_Y)
	if cell >= 17 and cell <= 24:
		return Vector2i(170 + 48 * (cell - 17), ROW_3_Y)
	if cell >= 26 and cell <= 33:
		return Vector2i(ROW_4_X[cell - 26], ROW_4_Y)
	return Vector2i.ZERO

static func row_of(cell: int) -> int:
	for ii in ROW_LAST_CELLS.size():
		if cell <= ROW_LAST_CELLS[ii]:
			return ii + 1
	return ROW_LAST_CELLS.size() + 1

static func finish_position(level: int) -> int:
	return LONG_FINISH if level >= LONG_LEVEL else SHORT_FINISH

static func is_finished(position: int, level: int) -> bool:
	return position >= finish_position(level)

static func log_target(position: int) -> int:
	if position >= 1 and position <= 5:
		return 14 - position
	if position >= 8 and position <= 12:
		return 30 - position
	if position >= 17 and position <= 21:
		return 48 - position
	return -1

static func turtle_target(position: int) -> int:
	if position >= 9 and position <= 13:
		return 14 - position
	if position >= 17 and position <= 22:
		return 30 - position
	if position >= 26 and position <= 31:
		return 48 - position
	return -1

static func level_line(counter: int) -> int:
	var level = level_for(counter)
	if counter % SUPPLIES_PER_LEVEL != 0 or level >= LEVEL_COUNT:
		return 0
	return level

func deal(level: int) -> RrkNumberLumberBoard:
	var level_table: Dictionary = _tables["levels"][level - 1]
	var layouts: Array = level_table["layouts"]
	var index = _layout_index % layouts.size()
	_layout_index = (index + 1) % layouts.size()
	var board = RrkNumberLumberBoard.new()
	board.level = level
	board.cells = int(level_table["cells"])
	board.log_cells.assign(layouts[index]["logs"].map(func(cell): return int(cell)))
	board.turtle_cells.assign(layouts[index]["turtles"].map(func(cell): return int(cell)))
	board.grass_cells.assign(layouts[index]["grass"].map(func(cell): return int(cell)))
	board.buttons = buttons(level)
	return board

func buttons(level: int) -> Array[int]:
	var counts: Array[int] = []
	for choices in BUTTON_CHOICES[level - 1]:
		counts.append(choices[0] if choices.size() == 1 else choices[_random.randi_range(0, choices.size() - 1)])
	return counts

func grass_target(board: RrkNumberLumberBoard, position: int) -> int:
	var others: Array[int] = []
	for cell in board.grass_cells:
		if cell - 1 != position:
			others.append(cell - 1)
	if others.is_empty():
		return -1
	return others[_random.randi_range(0, others.size() - 1)]

func check(board: RrkNumberLumberBoard, position: int, jumps_left: int) -> Check:
	if is_finished(position, board.level):
		return Check.FINISH
	if jumps_left > 0:
		return Check.JUMP
	match board.kind_of(position + 1):
		RrkNumberLumberBoard.Kind.LOG:
			return Check.LOG
		RrkNumberLumberBoard.Kind.TURTLE:
			return Check.TURTLE
		RrkNumberLumberBoard.Kind.GRASS:
			return Check.GRASS
	return Check.REST

func carry_offset(kind: Check, position: int) -> int:
	var carry_dx: Array = _tables["carry_dx"]
	match kind:
		Check.TURTLE:
			return int(carry_dx[position])
		Check.LOG:
			return int(carry_dx[carry_dx.size() - 1 - position])
	return 0

func reward_step(counter: int, practice: bool) -> Reward:
	var due = _reward_next
	_reward_next = not _reward_next
	if due and not practice and counter < FULL_COUNTER:
		return Reward.SUPPLY
	return Reward.NONE
