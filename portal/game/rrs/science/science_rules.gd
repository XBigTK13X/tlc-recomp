class_name RrsScienceRules
extends RefCounted

static func first_open(answered: Array) -> int:
	return answered.find(false)

static func next_open(answered: Array, after: int) -> int:
	for offset in range(1, answered.size()):
		var candidate = (after + offset) % answered.size()
		if not answered[candidate]:
			return candidate
	return -1

static func is_short(turn: int) -> bool:
	return turn % 2 == 0
