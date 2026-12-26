extends RefCounted

const SEED = 4343
const DEALS = 200
const LEVEL_ROW = {"left_count": 2.0, "right_count": 1.0}
const ORDER_COUNT = 6

func run(runner: Node) -> void:
	_test_deal(runner)
	_test_sides(runner)
	_test_points(runner)
	_test_one_try_and_order(runner)
	_test_bonus(runner)
	_test_store_and_restore(runner)
	_test_stored_copies(runner)
	_test_refused_stores(runner)
	_test_open_passages(runner)
	_test_list_turns(runner)

func _random(offset: int = 0) -> RandomNumberGenerator:
	var random = RandomNumberGenerator.new()
	random.seed = SEED + offset
	return random

func _round(offset: int = 0) -> RrsScienceRound:
	return RrsScienceRound.create(LEVEL_ROW, _random(offset))

func _is_right_answer_left(dealt: RrsScienceRound) -> bool:
	return dealt.section() > int(LEVEL_ROW.right_count)

func _answer(dealt: RrsScienceRound, correct: bool) -> bool:
	return dealt.answer(_is_right_answer_left(dealt) == correct)

func _test_deal(runner: Node) -> void:
	var random = _random()
	var orders = {}
	var whole = true
	for ii in DEALS:
		var dealt = RrsScienceRound.create(LEVEL_ROW, random)
		var sorted = dealt.sections.duplicate()
		sorted.sort()
		whole = whole and sorted == [1, 2, 3] and dealt.answered == [false, false, false] and dealt.current == 0 and dealt.earned == 0
		orders[str(dealt.sections)] = true
	runner.assert_true(whole, "a science deal holds sections 1, 2, 3 once each, all open")
	runner.assert_eq(orders.size(), ORDER_COUNT, "every order of the science passages occurs")

func _test_sides(runner: Node) -> void:
	var right_by_left = {}
	for ii in 3:
		var dealt = _round()
		dealt.current = ii
		right_by_left[dealt.section()] = dealt.answer(true)
	runner.assert_eq([right_by_left.get(1), right_by_left.get(2), right_by_left.get(3)], [false, true, true], "section 1 belongs to the right button, 2 and 3 to the left")

func _test_points(runner: Node) -> void:
	var dealt = _round()
	runner.assert_true(not _answer(dealt, false), "a wrong science answer is reported")
	runner.assert_eq(dealt.earned, 0, "a wrong first answer stays at 0")
	dealt = _round()
	var totals: Array[int] = []
	for correct in [true, false, true]:
		runner.assert_eq(_answer(dealt, correct), correct, "a science answer reports right or wrong")
		totals.append(dealt.earned)
		dealt.move_on()
	runner.assert_eq(totals, [10, 5, 15] as Array[int], "right adds 10 and wrong takes 5")
	runner.assert_eq(dealt.possible(), 30, "a science round can earn 30")

func _test_one_try_and_order(runner: Node) -> void:
	var dealt = _round()
	_answer(dealt, false)
	runner.assert_true(not _answer(dealt, true) and dealt.earned == 0, "a wrong answer uses the passage up")
	var visited: Array[int] = [dealt.current]
	dealt.current = 1
	_answer(dealt, true)
	runner.assert_true(dealt.move_on() and dealt.current == 2, "the next open passage follows")
	visited.append(dealt.current)
	_answer(dealt, true)
	runner.assert_true(dealt.is_complete() and not dealt.move_on(), "nothing follows the third passage")
	dealt = _round()
	dealt.current = 2
	_answer(dealt, true)
	runner.assert_true(dealt.move_on() and dealt.current == 0, "the passages go round")

func _test_bonus(runner: Node) -> void:
	var dealt = _round()
	var bonuses: Array[int] = []
	for earned in [0, 15, 25, 30]:
		dealt.earned = earned
		bonuses.append(dealt.bonus())
	runner.assert_eq(bonuses, [0, 0, 0, 100] as Array[int], "the science bonus needs all 30 points")

func _test_store_and_restore(runner: Node) -> void:
	var dealt = _round()
	_answer(dealt, true)
	var restored = RrsScienceRound.restore(LEVEL_ROW, dealt.to_store())
	runner.assert_true(restored != null, "a stored science round is restored")
	if restored == null:
		return
	runner.assert_eq([restored.sections, restored.answered, restored.earned], [dealt.sections, dealt.answered, 10], "order, answers, and points are restored")
	runner.assert_eq(restored.current, 1, "a restored round starts at the first open passage")
	runner.assert_true(_answer(restored, true) and restored.earned == 20, "a restored round keeps its sides")

func _test_stored_copies(runner: Node) -> void:
	var dealt = _round()
	var stored = dealt.to_store()
	var before = stored.duplicate(true)
	_answer(dealt, true)
	runner.assert_eq(stored, before, "playing on does not change the stored data")
	var restored = RrsScienceRound.restore(LEVEL_ROW, stored)
	_answer(restored, true)
	restored.sections.reverse()
	runner.assert_eq(stored, before, "changing a restored round does not change the stored data")

func _test_refused_stores(runner: Node) -> void:
	var good = {"sections": [2, 1, 3], "answered": [true, false, false], "earned": 10}
	runner.assert_true(RrsScienceRound.restore(LEVEL_ROW, good) != null, "fitting stored data is accepted")
	var faults = [
		{"sections": [2, 1]},
		{"answered": [true, false]},
		{"sections": [2, 1, 4]},
		{"sections": [0, 1, 3]},
		{"sections": [2, 2, 3]},
		{"answered": [true, true, true]},
	]
	for fault in faults:
		var stored = good.duplicate(true)
		stored.merge(fault, true)
		runner.assert_true(RrsScienceRound.restore(LEVEL_ROW, stored) == null, "stored data is refused: %s" % str(fault))
	runner.assert_true(RrsScienceRound.restore(LEVEL_ROW, {}) == null, "empty stored data is refused")

func _test_open_passages(runner: Node) -> void:
	var none = [false, false, false]
	var some = [true, false, true]
	var all = [true, true, true]
	runner.assert_eq([RrsScienceRules.first_open(none), RrsScienceRules.first_open(some), RrsScienceRules.first_open(all)], [0, 1, -1], "the first open passage")
	runner.assert_eq([RrsScienceRules.next_open(none, 0), RrsScienceRules.next_open(none, 2)], [1, 0], "the next open passage with none answered")
	runner.assert_eq([RrsScienceRules.next_open(some, 0), RrsScienceRules.next_open(some, 2)], [1, 1], "the next open passage with some answered")
	runner.assert_eq(RrsScienceRules.next_open(all, 1), -1, "no next passage when all are answered")

func _test_list_turns(runner: Node) -> void:
	var turns = range(4).map(func(turn): return RrsScienceRules.is_short(turn))
	runner.assert_eq(turns, [true, false, true, false], "short and long lists take turns")
