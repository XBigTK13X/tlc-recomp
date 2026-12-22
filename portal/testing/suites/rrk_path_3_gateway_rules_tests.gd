extends RefCounted

const SEED = 3301
const ROUNDS = 100
const ROW = [2.0, 0.0, 9.0, 5.0]

func run(runner: Node) -> void:
	_test_tier(runner)
	_test_boards(runner)
	_test_numbers(runner)
	_test_wrong_numbers(runner)
	_test_judge(runner)
	_test_cels(runner)
	_test_mend_order(runner)

func _rules(layout: Array, seed_value: int = SEED) -> RrkBridgeGateRules:
	var rng = RandomNumberGenerator.new()
	rng.seed = seed_value
	return RrkBridgeGateRules.create(layout, rng)

func _test_tier(runner: Node) -> void:
	var ok = range(6).all(func(count): return not RrkBridgeGateRules.is_large(count))
	ok = ok and [6, 7, 13].all(func(count): return RrkBridgeGateRules.is_large(count))
	runner.assert_true(ok, "R1 the large puzzle starts at six supplies")

func _test_boards(runner: Node) -> void:
	var rules = _rules(ROW)
	runner.assert_true(rules.missing_boards == [1, 8, 4] and rules.missing() == 3, "R2 each nonzero entry removes one board")

func _test_numbers(runner: Node) -> void:
	var correct = true
	var different = true
	var slots: Dictionary = {}
	for round_index in ROUNDS:
		for layout in [ROW, [1, 2, 3, 4], [1, 2, 3, 4, 5, 0], [1, 2, 3, 4, 0, 0], [1, 2, 0, 0]]:
			var rules = _rules(layout, SEED + round_index)
			slots[rules.correct_slot] = true
			correct = correct and rules.numbers.size() == 3 and rules.numbers[rules.correct_slot] == rules.missing()
			var seen: Dictionary = {}
			for number in rules.numbers:
				seen[number] = true
				different = different and number >= 1 and number <= 6
			different = different and seen.size() == 3
	runner.assert_true(correct and slots.size() == 3, "R3 the correct slot holds the missing count and every slot is used")
	runner.assert_true(different, "R4 the three numbers are different pile numbers")

func _test_wrong_numbers(runner: Node) -> void:
	runner.assert_true(RrkBridgeGateRules.wrong_numbers(4, 4, 0) == [3, 2], "R5 a full row offers the two numbers below")
	runner.assert_true(RrkBridgeGateRules.wrong_numbers(1, 4, 0) == [2, 3], "R6 one missing board offers two and three")
	var ok = RrkBridgeGateRules.wrong_numbers(3, 4, 0) == [2, 4] and RrkBridgeGateRules.wrong_numbers(2, 6, 2) == [1, 3]
	runner.assert_true(ok, "R7 one below the width or two missing brackets the answer")
	var draws = range(3).map(func(draw): return RrkBridgeGateRules.wrong_numbers(4, 6, draw))
	runner.assert_true(draws == [[5, 6], [3, 5], [3, 2]], "R8 the general case follows the draw")

func _test_judge(runner: Node) -> void:
	var rules = _rules(ROW)
	var ok = rules.judge(rules.correct_slot) == RrkBridgeGateRules.Result.SOLVED
	for slot in 3:
		if slot == rules.correct_slot:
			continue
		var expected = RrkBridgeGateRules.Result.TOO_MANY if rules.numbers[slot] > rules.missing() else RrkBridgeGateRules.Result.TOO_FEW
		ok = ok and rules.judge(slot) == expected
	runner.assert_true(ok, "R9 a wrong slot is too many or too few")

func _test_cels(runner: Node) -> void:
	var ok = range(1, 7).all(func(number): return RrkBridgeGateRules.pile_cel(number) == 6 - number and RrkBridgeGateRules.card_cel(number) == 13 + number)
	runner.assert_true(ok, "R10 pile and card cels follow the number")

func _test_mend_order(runner: Node) -> void:
	var rules = _rules(ROW)
	runner.assert_true(rules.mend_order() == [8, 4, 1] and rules.missing_boards == [1, 8, 4], "R11 boards mend from the farthest")
