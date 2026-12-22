class_name RrkBridgeGateRules
extends RefCounted

enum Result { SOLVED, TOO_MANY, TOO_FEW }

const SLOT_COUNT = 3
const BOARD_COUNT = 10
const TIER_TWO_FROM = 6
const CARD_CEL_BASE = 13
const PILE_CEL_BASE = 6

var missing_boards: Array[int] = []
var numbers: Array[int] = []
var correct_slot = 0

static func is_large(supply_count: int) -> bool:
	return supply_count >= TIER_TWO_FROM

static func create(layout: Array, rng: RandomNumberGenerator) -> RrkBridgeGateRules:
	var rules = RrkBridgeGateRules.new()
	for entry in layout:
		var board = int(entry)
		if board >= 1 and board < BOARD_COUNT:
			rules.missing_boards.append(board - 1)
	rules.correct_slot = rng.randi_range(0, SLOT_COUNT - 1)
	var wrong = wrong_numbers(rules.missing(), layout.size(), rng.randi_range(0, SLOT_COUNT - 1))
	if rng.randi_range(0, 1) == 1:
		wrong.reverse()
	for slot in SLOT_COUNT:
		rules.numbers.append(rules.missing() if slot == rules.correct_slot else wrong.pop_front())
	return rules

static func wrong_numbers(missing: int, width: int, draw: int) -> Array[int]:
	if missing == width:
		return [missing - 1, missing - 2]
	if missing == 1:
		return [2, 3]
	if missing == width - 1 or missing == 2:
		return [missing - 1, missing + 1]
	var choices = [[missing + 1, missing + 2], [missing - 1, missing + 1], [missing - 1, missing - 2]]
	var result: Array[int] = []
	result.assign(choices[draw])
	return result

static func pile_cel(number: int) -> int:
	return PILE_CEL_BASE - number

static func card_cel(number: int) -> int:
	return CARD_CEL_BASE + number

func missing() -> int:
	return missing_boards.size()

func judge(slot: int) -> Result:
	if slot == correct_slot:
		return Result.SOLVED
	return Result.TOO_MANY if numbers[slot] > missing() else Result.TOO_FEW

func mend_order() -> Array[int]:
	var order = missing_boards.duplicate()
	order.sort()
	order.reverse()
	return order
