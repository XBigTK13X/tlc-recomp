class_name RrfBoardMeasureRules
extends RefCounted

enum Delivery { NOT_CARRIED, NOT_MEASURED, WRONG, RIGHT }

const NOTHING = -1
const BOARDS_PER_PROJECT = 4
const PROJECT_COUNT = 4
const BOARD_COUNT = 3
const UNIT_COUNT = 3
const LOOK_COUNT = 2
const FIRST_LEVEL = 1
const LAST_LEVEL = 3
const EXTRA_LENGTH = 5
const MEASURE_SLACK = 5
const END_HEIGHT = 30
const LONG_END_HEIGHT = 35
const MIDDLE_HEIGHT = 15

var _table: Dictionary
var _random_pick: RrfRandomPick
var _boards: Array[RrfBoardMeasureBoard] = []
var _level = FIRST_LEVEL
var _unit = 0
var _look = 0
var _asked_number = 0
var _asked_slot = 0
var _is_carrying_block = false
var _carried_board = NOTHING
var _delivered = NOTHING
var _was_stacked = false

static func create(table: Dictionary, random_pick: RrfRandomPick) -> RrfBoardMeasureRules:
	var rules = RrfBoardMeasureRules.new()
	rules._table = table
	rules._random_pick = random_pick
	return rules

static func project_for(rounds: int, finished_projects: int) -> int:
	return rounds if rounds < PROJECT_COUNT else finished_projects % PROJECT_COUNT

static func has_long_end(length: int) -> bool:
	return (length - END_HEIGHT - LONG_END_HEIGHT) % MIDDLE_HEIGHT == 0

static func middle_count(length: int) -> int:
	var last_height = LONG_END_HEIGHT if has_long_end(length) else END_HEIGHT
	return (length - END_HEIGHT - last_height) / MIDDLE_HEIGHT

func deal(level: int) -> void:
	_level = level
	_is_carrying_block = false
	_carried_board = NOTHING
	_delivered = NOTHING
	_was_stacked = false
	_unit = _random_pick.pick("board_measure_unit", UNIT_COUNT)
	_look = _random_pick.pick("board_measure_look", LOOK_COUNT)
	var numbers = _draw_numbers()
	_asked_number = numbers[0]
	_boards.clear()
	for ii in numbers.size():
		_boards.append(RrfBoardMeasureBoard.create(_length_of(numbers[ii]), ii == 0))
	_asked_slot = _random_pick.pick("board_measure_slot", BOARD_COUNT)
	var asked = _boards[0]
	_boards[0] = _boards[_asked_slot]
	_boards[_asked_slot] = asked

func unit() -> int:
	return _unit

func unit_length() -> int:
	return int(_table["units"][_unit])

func look() -> int:
	return _look

func level() -> int:
	return _level

func boards() -> Array[RrfBoardMeasureBoard]:
	return _boards

func whole() -> int:
	return _asked_number if _level == FIRST_LEVEL else _asked_number / 2

func has_half() -> bool:
	return _level != FIRST_LEVEL and _asked_number % 2 == 1

func is_one() -> bool:
	var length = _boards[_asked_slot].length
	return length == unit_length() or length == unit_length() + EXTRA_LENGTH

func take_block(block_unit: int) -> bool:
	if block_unit != _unit or not _has_empty_hands():
		return false
	_is_carrying_block = true
	return true

func put_block_back() -> bool:
	if not _is_carrying_block:
		return false
	_is_carrying_block = false
	return true

func has_block() -> bool:
	return _is_carrying_block

func carried_board() -> int:
	return _carried_board

func can_stack(slot: int) -> bool:
	return _is_carrying_block and _stands_at(slot) and not is_covered(slot)

func stack(slot: int) -> bool:
	if not can_stack(slot):
		return false
	_boards[slot].blocks += 1
	_was_stacked = true
	return true

func is_covered(slot: int) -> bool:
	return _boards[slot].blocks * unit_length() >= _boards[slot].length

func was_stacked() -> bool:
	return _was_stacked

func take_board(slot: int) -> bool:
	if not _has_empty_hands() or not _stands_at(slot):
		return false
	_carried_board = slot
	return true

func put_board_back() -> int:
	var slot = _carried_board
	_carried_board = NOTHING
	return slot

func is_measured(slot: int) -> bool:
	return _boards[slot].blocks * unit_length() + MEASURE_SLACK >= _boards[slot].length

func deliver() -> int:
	if _carried_board == NOTHING:
		return Delivery.NOT_CARRIED
	if not is_measured(_carried_board):
		return Delivery.NOT_MEASURED
	_delivered = put_board_back()
	return Delivery.RIGHT if _boards[_delivered].is_asked else Delivery.WRONG

func delivered() -> int:
	return _delivered

func is_too_long() -> bool:
	return _delivered != NOTHING and _boards[_delivered].length > _boards[_asked_slot].length

func remove_delivered() -> void:
	if _delivered != NOTHING:
		_boards[_delivered].is_gone = true

func _has_empty_hands() -> bool:
	return not _is_carrying_block and _carried_board == NOTHING

func _stands_at(slot: int) -> bool:
	return slot >= 0 and slot < _boards.size() and not _boards[slot].is_gone

func _draw_numbers() -> Array[int]:
	var draw: Array = _table["draws"][_level - FIRST_LEVEL][_unit]
	var numbers: Array[int] = []
	for ii in BOARD_COUNT:
		var site = "board_measure_length_%d_%d_%d" % [_level, _unit, ii]
		var number = _random_pick.pick(site, int(draw[0])) + int(draw[1])
		while numbers.has(number):
			number = _random_pick.pick(site, int(draw[0])) + int(draw[1])
		numbers.append(number)
	return numbers

func _length_of(number: int) -> int:
	if _level == FIRST_LEVEL:
		return number * unit_length()
	var length = number * unit_length() / 2
	return length + EXTRA_LENGTH if _level == LAST_LEVEL else length
