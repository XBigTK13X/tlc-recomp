class_name RrkTurtleGateRules
extends RefCounted

const SLOT_COUNT = 3
const LETTER_COUNT = 26

var letters: Array[int] = []
var correct_slot = 0
var picture = 0

var _letter_cels: Array = []

static func create(table: Dictionary, rng: RandomNumberGenerator) -> RrkTurtleGateRules:
	var rules = RrkTurtleGateRules.new()
	rules._letter_cels = table.letter_cels
	while rules.letters.size() < SLOT_COUNT:
		var letter = rng.randi_range(0, LETTER_COUNT - 1)
		if rules._fits(table, letter):
			rules.letters.append(letter)
	rules.correct_slot = rng.randi_range(0, SLOT_COUNT - 1)
	var pictures: Array = table.pictures[rules.letters[rules.correct_slot]]
	rules.picture = int(pictures[rng.randi_range(0, pictures.size() - 1)])
	return rules

func judge(slot: int) -> bool:
	return slot == correct_slot

func letter_cel(slot: int) -> int:
	return int(_letter_cels[letters[slot]])

func _fits(table: Dictionary, letter: int) -> bool:
	if table.pictures[letter].is_empty() or letters.has(letter):
		return false
	return letters.all(func(earlier): return not table.excluded[earlier].any(func(other): return int(other) == letter))
