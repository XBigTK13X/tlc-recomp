extends RefCounted

const DRAWS = 200

func run(runner: Node) -> void:
	_test_key_count(runner)
	_test_three_keys(runner)
	_test_four_keys(runner)
	_test_judge(runner)
	_test_cels_and_palette(runner)

func _draws(supply_count: int) -> Array:
	var rng = RandomNumberGenerator.new()
	rng.seed = 7
	var result: Array = []
	for ii in DRAWS:
		result.append(RrkKeyGateRules.create(supply_count, rng))
	return result

func _count_keys(rules: RrkKeyGateRules, shape_matches: bool, color_matches: bool) -> int:
	var count = 0
	for ii in rules.key_count:
		if ii != rules.target and (rules.shapes[ii] == rules.target_shape()) == shape_matches and (rules.colors[ii] == rules.target_color()) == color_matches:
			count += 1
	return count

func _test_key_count(runner: Node) -> void:
	var low = _draws(5).all(func(rules): return rules.key_count == 3 and rules.shapes.size() == 3)
	var zero = _draws(0).all(func(rules): return rules.key_count == 3)
	var high = _draws(6).all(func(rules): return rules.key_count == 4 and rules.shapes.size() == 4)
	runner.assert_true(low and zero and high, "R1 up to 5 supplies gives 3 keys and 6 or more gives 4")

func _test_three_keys(runner: Node) -> void:
	var ok = true
	for rules in _draws(0):
		ok = ok and rules.shapes[0] != rules.shapes[1] and rules.shapes[0] != rules.shapes[2] and rules.shapes[1] != rules.shapes[2]
		ok = ok and rules.colors.all(func(color): return color == rules.target_color())
	runner.assert_true(ok, "R2 three keys differ in shape and share the lock color")

func _test_four_keys(runner: Node) -> void:
	var shape_only = true
	var color_only = true
	var neither = true
	for rules in _draws(9):
		shape_only = shape_only and _count_keys(rules, true, false) == 1
		color_only = color_only and _count_keys(rules, false, true) == 1
		neither = neither and _count_keys(rules, false, false) == 1
	runner.assert_true(shape_only, "R3 one other key has the target shape and not the color")
	runner.assert_true(color_only, "R4 one other key has the target color and not the shape")
	runner.assert_true(neither, "R5 the last key has neither")

func _test_judge(runner: Node) -> void:
	var single = true
	for rules in _draws(0) + _draws(9):
		var solved = range(rules.key_count).filter(func(index): return rules.judge(index) == RrkKeyGateRules.Result.SOLVED)
		single = single and solved == [rules.target]
	runner.assert_true(single, "R6 exactly one key solves and it is the target")
	var rules = RrkKeyGateRules.new()
	rules.key_count = 4
	rules.shapes = [0, 0, 1, 2] as Array[int]
	rules.colors = [0, 1, 0, 2] as Array[int]
	var results = range(4).map(func(index): return rules.judge(index))
	runner.assert_true(results == [RrkKeyGateRules.Result.SOLVED, RrkKeyGateRules.Result.SHAPE_ONLY, RrkKeyGateRules.Result.COLOR_ONLY, RrkKeyGateRules.Result.NEITHER], "R7 judge reports the match")

func _test_cels_and_palette(runner: Node) -> void:
	var cels = true
	for shape in 4:
		for color in 6:
			cels = cels and RrkKeyGateRules.key_cel(shape, color) == 36 + 6 * shape + color
	runner.assert_true(cels, "R8 key cel is 36 plus six per shape plus the color")
	var bytes = PackedByteArray()
	for ii in 768:
		bytes.append(ii % 251)
	var sources = [214, 220, 217, 223, 226, 229]
	var exact = true
	for color in 6:
		var patched = RrkKeyGateRules.lock_palette(bytes, color)
		for ii in 768:
			var entry = ii / 3
			var expected = bytes[ii] if entry < 211 or entry > 213 else bytes[(sources[color] + entry - 211) * 3 + ii % 3]
			exact = exact and patched[ii] == expected
	runner.assert_true(exact, "R9 lock palette copies the color entries onto 211 to 213 only")
