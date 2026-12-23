extends RefCounted

const SEED = 7
const DEALS = 600
const CLASS_ONE_ROWS = [[1, 2, -1], [3, 4, -1], [5, 1, -1], [2, 4, -1]]
const CLASS_TWO_ROWS = [[1, 2, 3], [2, 3, 4], [3, 4, 5], [1, 4, 5]]
const SPOTS = [Vector2i(160, 170), Vector2i(370, 170)]
const PLACES = [Vector2i(118, 313), Vector2i(406, 313)]

func run(runner: Node) -> void:
	_test_classes(runner)
	_test_rows(runner)
	_test_presses(runner)
	_test_swim(runner)

func _rules(seed_value: int = SEED) -> RrfWeekDaysRules:
	var random = RandomNumberGenerator.new()
	random.seed = seed_value
	var random_pick = RrfRandomPick.new()
	random_pick.random = random
	return RrfWeekDaysRules.create({"rows": [CLASS_ONE_ROWS, CLASS_TWO_ROWS], "solved_for_class_two": 2}, random_pick, random)

func _test_classes(runner: Node) -> void:
	runner.assert_true([0, 1, 2, 3].map(func(solved): return RrfWeekDaysRules.day_class(solved, 2)) == [1, 1, 2, 2], "two solved weeks move to class 2")
	for solved in [0, 1, 2]:
		var rules = _rules()
		rules.deal(solved)
		runner.assert_true(rules.missing_days().size() == (2 if solved < 2 else 3), str(solved) + " solved misses its count of days")

func _test_rows(runner: Node) -> void:
	for case in [[0, CLASS_ONE_ROWS], [2, CLASS_TWO_ROWS]]:
		var rules = _rules()
		var orders = {}
		var rows = {}
		var spots_match = true
		for ii in DEALS:
			rules.deal(case[0])
			var order: Array = [-1, -1, -1]
			for day in rules.missing_days():
				order[rules.spot_of(day)] = day
				spots_match = spots_match and not rules.is_placed(day)
			spots_match = spots_match and range(7).all(func(day): return rules.is_placed(day) != rules.missing_days().has(day))
			orders[str(order)] = true
			var row = order.duplicate()
			row.sort()
			rows[str(row)] = true
		runner.assert_true(rows.size() == 4 and spots_match, "all four rows come and the others are placed " + str(rows.keys()))
		runner.assert_true(orders.size() == 24, "every order of the three entries comes " + str(orders.size()))

func _test_presses(runner: Node) -> void:
	var rules = _rules()
	rules.deal(2)
	var days = rules.missing_days()
	days.sort()
	runner.assert_true(rules.next_day() == days[0], "the next day is the lowest missing one")
	runner.assert_true(rules.press(days[1]) == RrfWeekDaysRules.Verdict.WRONG and rules.is_under(days[1]) and not rules.can_press(days[1]), "a wrong day goes under")
	runner.assert_true(rules.press(days[1]) == RrfWeekDaysRules.Verdict.NONE, "a sunk day cannot be pressed")
	runner.assert_true(rules.press(days[2]) == RrfWeekDaysRules.Verdict.WRONG, "a second one joins it")
	runner.assert_true(rules.press(days[0]) == RrfWeekDaysRules.Verdict.RIGHT and not rules.is_placed(days[0]), "the right day is not placed yet")
	var sunk = rules.surface()
	sunk.sort()
	runner.assert_true(sunk == [days[1], days[2]] and rules.can_press(days[1]) and rules.surface().is_empty(), "both come up")
	for index in days.size():
		rules.place(days[index])
		runner.assert_true(rules.is_complete() == (index == days.size() - 1) and rules.next_day() == (days[index + 1] if index < days.size() - 1 else -1), "placing moves the next day on")
	runner.assert_true(rules.press(days[0]) == RrfWeekDaysRules.Verdict.NONE, "a placed day does nothing")

func _test_swim(runner: Node) -> void:
	for index in 2:
		var start: Vector2i = SPOTS[index]
		var goal: Vector2i = PLACES[index]
		var goes_left = goal.x < start.x
		var steps = RrfWeekDaysRules.swim_steps(start, goal)
		var side = 7 if goes_left else 0
		var frames: Array = steps.map(func(step): return step.frame)
		var within = steps.all(func(step): return step.position.y <= goal.y and (step.position.x >= goal.x - 8 if goes_left else step.position.x <= goal.x))
		runner.assert_true(steps.size() == 30 and within, "thirty steps inside the limits " + str(steps.size()))
		runner.assert_true(steps[-1].position == goal and steps[-1].frame == 0, "it ends at the goal facing frame 0")
		runner.assert_true(frames.slice(0, 6) == [4, 4, 4, 4, 4, 4] and steps[5].position.y == 230, "it swims down facing front")
		var turn: Array = [5, 6, 7] if goes_left else [3, 2, 1, 0]
		runner.assert_true(frames.slice(6, 6 + turn.size()) == turn and frames.count(side) >= 2, "it turns to the side of its place")
		runner.assert_true(frames.slice(-4) == [3, 2, 1, 0], "it settles")
