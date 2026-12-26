class_name RrsMirrorRules
extends RefCounted

const SECTIONS_PER_ROUND = 3
const BONUS_POINTS = 100
const DEMONSTRATION_LEVELS: Array[int] = [0, 2, 4, 8]

static func deal(left_count: int, right_count: int, random: RandomNumberGenerator) -> Array[int]:
	var remaining: Array = range(1, left_count + right_count + 1)
	var sections: Array[int] = []
	while sections.size() < SECTIONS_PER_ROUND and not remaining.is_empty():
		sections.append(remaining.pop_at(random.randi_range(0, remaining.size() - 1)))
	return sections

static func is_left(section: int, right_count: int) -> bool:
	return section > right_count

static func bonus(earned: int, possible: int) -> int:
	return BONUS_POINTS if earned == possible else 0

static func has_demonstration(level: int, finished: int) -> bool:
	return finished == RrsProgress.NOT_FINISHED and level in DEMONSTRATION_LEVELS
