extends RefCounted

const DRAWS = 300

func run(runner: Node) -> void:
	_test_level(runner)
	_test_choice_count(runner)
	_test_target(runner)
	_test_low_levels(runner)
	_test_high_levels(runner)
	_test_choices(runner)
	_test_height_rank(runner)
	_test_judge(runner)

func _draws(supply_count: int) -> Array:
	var rng = RandomNumberGenerator.new()
	rng.seed = 11
	var result: Array = []
	for ii in DRAWS:
		result.append(RrkStairGateRules.create(supply_count, rng))
	return result

func _seen(supply_count: int, value: Callable) -> Array:
	var seen: Array = []
	for rules in _draws(supply_count):
		if not seen.has(value.call(rules)):
			seen.append(value.call(rules))
	seen.sort()
	return seen

func _test_level(runner: Node) -> void:
	var levels = [0, 2, 3, 5, 6, 8, 9, 12, 40].map(func(count): return RrkStairGateRules.level_for(count))
	runner.assert_true(levels == [1, 1, 2, 2, 3, 3, 4, 4, 4], "R1 three supplies per level up to four")

func _test_choice_count(runner: Node) -> void:
	var counts = [0, 3, 6, 9].map(func(count): return _seen(count, func(rules): return rules.choices.size()))
	runner.assert_true(counts == [[2], [2], [4], [4]], "R2 two choices at levels 1 and 2, four at 3 and 4")

func _test_target(runner: Node) -> void:
	var ok = true
	for supplies in [0, 9]:
		ok = ok and _seen(supplies, func(rules): return rules.target) == [0, 1]
		ok = ok and _draws(supplies).all(func(rules): return rules.choices[rules.target] == rules.missing)
	runner.assert_true(ok, "R3 the right block is in slot 0 or 1")

func _test_low_levels(runner: Node) -> void:
	var missing = _seen(0, func(rules): return rules.missing)
	runner.assert_true(missing == [1, 2] and _seen(3, func(rules): return rules.missing) == [1, 2], "R4 levels 1 and 2 miss height 1 or 2")

func _test_high_levels(runner: Node) -> void:
	var missing = _seen(6, func(rules): return rules.missing)
	runner.assert_true(missing == [0, 1, 2, 3] and _seen(9, func(rules): return rules.missing) == [0, 1, 2, 3], "R5 levels 3 and 4 miss height 0 to 3")

func _test_choices(runner: Node) -> void:
	var ok = true
	for supplies in [0, 9]:
		for rules in _draws(supplies):
			var unique: Dictionary = {}
			for height_id in rules.choices:
				unique[height_id] = true
				ok = ok and height_id >= 0 and height_id < RrkStairGateRules.HEIGHT_COUNT
			ok = ok and unique.size() == rules.choices.size()
	runner.assert_true(ok, "R6 choices are all different heights")

func _test_height_rank(runner: Node) -> void:
	var order = [0, 1, 2, 3, 4]
	order.sort_custom(func(first, second): return RrkStairGateRules.height_rank(first) < RrkStairGateRules.height_rank(second))
	runner.assert_true(order == [4, 0, 1, 2, 3], "R7 heights rank tallest first")

func _test_judge(runner: Node) -> void:
	var rules = RrkStairGateRules.new()
	rules.choices.assign([1, 4, 3, 0])
	rules.missing = 1
	rules.target = 0
	var results = range(4).map(func(slot): return rules.judge(slot))
	var expected = [RrkStairGateRules.Result.SOLVED, RrkStairGateRules.Result.TOO_TALL, RrkStairGateRules.Result.TOO_SHORT, RrkStairGateRules.Result.TOO_TALL]
	runner.assert_true(results == expected, "R8 a wrong block is too tall or too short")
