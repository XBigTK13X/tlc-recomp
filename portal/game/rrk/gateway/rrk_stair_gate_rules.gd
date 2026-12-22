class_name RrkStairGateRules
extends RefCounted

enum Result { SOLVED, TOO_TALL, TOO_SHORT }

const HEIGHT_COUNT = 5
const TWO_CHOICE_TOP_LEVEL = 2
const TOP_LEVEL = 4
const SUPPLIES_PER_LEVEL = 3
const FEW_CHOICES = 2
const MANY_CHOICES = 4
const HEIGHT_ORDER = [4, 0, 1, 2, 3]

var level = 1
var choices: Array[int] = []
var missing = 0
var target = 0

static func level_for(supply_count: int) -> int:
	return mini(supply_count / SUPPLIES_PER_LEVEL + 1, TOP_LEVEL)

static func height_rank(height_id: int) -> int:
	return HEIGHT_ORDER.find(height_id)

static func create(supply_count: int, rng: RandomNumberGenerator) -> RrkStairGateRules:
	var rules = RrkStairGateRules.new()
	rules.level = level_for(supply_count)
	var few = rules.level <= TWO_CHOICE_TOP_LEVEL
	rules.target = rng.randi_range(0, 1)
	rules.missing = rng.randi_range(1, 2) if few else rng.randi_range(0, 3)
	var spare: Array = range(HEIGHT_COUNT)
	spare.erase(rules.missing)
	for slot in (FEW_CHOICES if few else MANY_CHOICES):
		if slot == rules.target:
			rules.choices.append(rules.missing)
		else:
			rules.choices.append(spare.pop_at(rng.randi_range(0, spare.size() - 1)))
	return rules

func judge(slot: int) -> Result:
	if slot == target:
		return Result.SOLVED
	if height_rank(choices[slot]) < height_rank(missing):
		return Result.TOO_TALL
	return Result.TOO_SHORT
