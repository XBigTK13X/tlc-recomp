extends RefCounted

const SEED = 4400
const ROUNDS = 200

func run(runner: Node) -> void:
	_test_create(runner)
	_test_moves(runner)
	_test_feedback(runner)

func _create(supplies: int, seed_value: int) -> RrkLadderGateRules:
	var rng = RandomNumberGenerator.new()
	rng.seed = seed_value
	return RrkLadderGateRules.create(supplies, rng)

func _at(height: int, position: int, two_axis: bool = true) -> RrkLadderGateRules:
	var rules = RrkLadderGateRules.new()
	rules.two_axis = two_axis
	rules.height = height
	rules.position = position
	return rules

func _test_create(runner: Node) -> void:
	var tiers = range(6).all(func(count): return not _create(count, SEED).two_axis)
	tiers = tiers and [6, 7, 13].all(func(count): return _create(count, SEED).two_axis)
	runner.assert_true(tiers, "R1 two axes start at six supplies")
	var heights: Dictionary = {}
	var positions: Dictionary = {}
	var fixed = true
	for round_index in ROUNDS:
		var small = _create(0, SEED + round_index)
		var large = _create(9, SEED + round_index)
		heights[small.height] = int(heights.get(small.height, 0)) + 1
		fixed = fixed and small.position == 3
		positions[large.position] = true
	var found = heights.keys()
	found.sort()
	runner.assert_true(found == [0, 1, 3] and heights[3] > heights[0] and heights[3] > heights[1], "R2 the ladder starts at height 0, 1, or twice as often 3")
	var small_rules = _create(0, SEED)
	var allowed = small_rules.allows(RrkLadderGateRules.Move.UP) and small_rules.allows(RrkLadderGateRules.Move.DOWN)
	allowed = allowed and not small_rules.allows(RrkLadderGateRules.Move.LEFT) and not small_rules.allows(RrkLadderGateRules.Move.RIGHT)
	runner.assert_true(fixed and allowed, "R3 one axis stays at position 3 without side moves")
	found = positions.keys()
	found.sort()
	runner.assert_true(found == [1, 2, 3, 4, 5], "R4 two axes start anywhere from 1 to 5")

func _test_moves(runner: Node) -> void:
	var rules = _at(3, 5)
	rules.move(RrkLadderGateRules.Move.UP)
	rules.move(RrkLadderGateRules.Move.RIGHT)
	var ok = rules.height == 3 and rules.position == 5
	rules.move(RrkLadderGateRules.Move.DOWN)
	rules.move(RrkLadderGateRules.Move.LEFT)
	ok = ok and rules.height == 2 and rules.position == 4
	rules = _at(0, 1)
	rules.move(RrkLadderGateRules.Move.DOWN)
	rules.move(RrkLadderGateRules.Move.LEFT)
	ok = ok and rules.height == 0 and rules.position == 1
	runner.assert_true(ok, "R5 a move changes one value by one and clamps")
	ok = true
	for case in [[1, 3, RrkLadderGateRules.Move.UP], [3, 3, RrkLadderGateRules.Move.DOWN], [2, 2, RrkLadderGateRules.Move.RIGHT], [2, 4, RrkLadderGateRules.Move.LEFT]]:
		rules = _at(case[0], case[1])
		ok = ok and not rules.is_solved() and rules.move(case[2]) == RrkLadderGateRules.Feedback.SOLVED and rules.is_solved()
	ok = ok and not _at(2, 2).is_solved() and not _at(1, 3).is_solved()
	runner.assert_true(ok, "R6 solved exactly at height 2 position 3 after any move")

func _result(height: int, position: int, move: RrkLadderGateRules.Move) -> RrkLadderGateRules.Feedback:
	return _at(height, position).move(move)

func _test_feedback(runner: Node) -> void:
	var feedback = RrkLadderGateRules.Feedback
	var up = RrkLadderGateRules.Move.UP
	var down = RrkLadderGateRules.Move.DOWN
	var left = RrkLadderGateRules.Move.LEFT
	var right = RrkLadderGateRules.Move.RIGHT
	var ok = _result(0, 1, up) == feedback.CLOSER and _result(1, 1, up) == feedback.HEIGHT_RIGHT
	ok = ok and _result(2, 1, up) == feedback.TOO_HIGH and _result(3, 1, up) == feedback.TOO_HIGH
	runner.assert_true(ok, "R7 up feedback follows the new height")
	ok = _result(0, 1, down) == feedback.TOO_LOW and _result(2, 1, down) == feedback.TOO_LOW and _result(3, 1, down) == feedback.HEIGHT_RIGHT
	runner.assert_true(ok, "R8 down feedback follows the new height")
	ok = _result(0, 1, right) == feedback.CLOSER and _result(0, 2, right) == feedback.POSITION_RIGHT
	ok = ok and _result(0, 3, right) == feedback.PASSED and _result(0, 5, right) == feedback.PASSED
	runner.assert_true(ok, "R9 right feedback follows the new position")
	ok = _result(0, 5, left) == feedback.CLOSER and _result(0, 4, left) == feedback.POSITION_RIGHT
	ok = ok and _result(0, 3, left) == feedback.PASSED and _result(0, 1, left) == feedback.PASSED
	runner.assert_true(ok, "R10 left feedback follows the new position")
	runner.assert_true(range(1, 6).map(func(position): return RrkLadderGateRules.ladder_x(position)) == [140, 220, 302, 380, 460], "R11 the ladder has five x positions")
