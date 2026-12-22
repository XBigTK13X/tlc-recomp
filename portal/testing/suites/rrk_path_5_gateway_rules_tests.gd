extends RefCounted

const SEEDS = 400

func run(runner: Node) -> void:
	_test_letters(runner)
	_test_answer(runner)

func _table() -> Dictionary:
	var pictures: Array = []
	var excluded: Array = []
	var cels: Array = []
	for letter in RrkTurtleGateRules.LETTER_COUNT:
		var used = letter < 6
		pictures.append([float(letter * 2), float(letter * 2 + 1)] if used else [])
		excluded.append([])
		cels.append(float(letter + 3) if used else -1.0)
	excluded[0] = [1.0]
	excluded[1] = [2.0]
	excluded[3] = [4.0, 5.0]
	return {"pictures": pictures, "excluded": excluded, "letter_cels": cels}

func _rounds() -> Array:
	var table = _table()
	var rounds: Array = []
	for seed_value in SEEDS:
		var rng = RandomNumberGenerator.new()
		rng.seed = seed_value
		rounds.append(RrkTurtleGateRules.create(table, rng))
	return rounds

func _test_letters(runner: Node) -> void:
	var table = _table()
	var rounds = _rounds()
	var blocks = func(first, later): return table.excluded[first].has(float(later))
	runner.assert_true(rounds.all(func(rules): return rules.letters.size() == 3 and rules.letters.all(func(letter): return not table.pictures[letter].is_empty())), "R1 every letter has a picture")
	runner.assert_true(rounds.all(func(rules): return rules.letters[0] != rules.letters[1] and rules.letters[0] != rules.letters[2] and rules.letters[1] != rules.letters[2]), "R2 the letters differ")
	runner.assert_true(rounds.all(func(rules): return not blocks.call(rules.letters[0], rules.letters[1])), "R3 slot 1 is allowed after slot 0")
	runner.assert_true(rounds.all(func(rules): return not blocks.call(rules.letters[0], rules.letters[2]) and not blocks.call(rules.letters[1], rules.letters[2])), "R4 slot 2 is allowed after both")
	runner.assert_true(rounds.any(func(rules): return blocks.call(rules.letters[1], rules.letters[0])), "R3 the exclusion is directional")

func _test_answer(runner: Node) -> void:
	var table = _table()
	var rounds = _rounds()
	var slots = rounds.map(func(rules): return rules.correct_slot)
	runner.assert_true([0, 1, 2].all(func(slot): return slots.has(slot)) and slots.all(func(slot): return slot >= 0 and slot < 3), "R5 the correct slot covers 0 to 2")
	runner.assert_true(rounds.all(func(rules): return table.pictures[rules.letters[rules.correct_slot]].has(float(rules.picture))), "R6 the picture belongs to the correct letter")
	runner.assert_true(rounds.all(func(rules): return range(3).all(func(slot): return rules.judge(slot) == (slot == rules.correct_slot))), "R7 only the correct slot is right")
	runner.assert_true(rounds.all(func(rules): return range(3).all(func(slot): return rules.letter_cel(slot) == rules.letters[slot] + 3)), "R8 the letter cel comes from the table")
