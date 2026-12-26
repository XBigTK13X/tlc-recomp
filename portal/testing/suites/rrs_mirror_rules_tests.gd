extends RefCounted

const SEED = 3131
const DEALS = 300
const COUNT_PAIRS = [[3, 3], [6, 6], [10, 8]]

func run(runner: Node) -> void:
	_test_deal(runner)
	_test_kinds(runner)
	_test_points(runner)
	_test_one_try_and_order(runner)
	_test_bonus(runner)
	_test_new_round(runner)
	_test_stored_result(runner)
	_test_explanations(runner)
	_test_demonstrations(runner)

func _random(offset: int = 0) -> RandomNumberGenerator:
	var random = RandomNumberGenerator.new()
	random.seed = SEED + offset
	return random

func _round(offset: int = 0) -> RrsMirrorRound:
	return RrsMirrorRound.create({"left_count": 2.0, "right_count": 4.0}, _random(offset))

func _answer_of(dealt: RrsMirrorRound) -> bool:
	return RrsMirrorRules.is_left(dealt.section(), 4)

func _test_deal(runner: Node) -> void:
	var random = _random()
	for pair in COUNT_PAIRS:
		var total: int = pair[0] + pair[1]
		var seen = {}
		var sound = true
		for ii in DEALS:
			var sections = RrsMirrorRules.deal(pair[0], pair[1], random)
			var distinct = {}
			for section in sections:
				distinct[section] = true
				seen[section] = true
				sound = sound and section >= 1 and section <= total
			sound = sound and sections.size() == 3 and distinct.size() == 3
		runner.assert_true(sound, "mirror deal of %d has 3 different sections in range" % total)
		runner.assert_eq(seen.size(), total, "mirror deal of %d reaches every section" % total)

func _test_kinds(runner: Node) -> void:
	var kinds = range(1, 7).map(func(section): return RrsMirrorRules.is_left(section, 4))
	runner.assert_eq(kinds, [false, false, false, false, true, true], "mirror sections above the right count are left")

func _test_points(runner: Node) -> void:
	var mixed = _round()
	var results: Array = []
	var totals: Array = []
	for right in [true, false, true]:
		results.append(mixed.answer(_answer_of(mixed) == right))
		totals.append(mixed.earned)
		mixed.move_on()
	runner.assert_eq(results, [true, false, true], "mirror answer says whether it was right")
	runner.assert_eq(totals, [10, 5, 15], "mirror right adds 10 and wrong takes 5")
	runner.assert_eq(mixed.possible(), 30, "mirror possible points")
	var wrong_first = _round()
	wrong_first.answer(not _answer_of(wrong_first))
	runner.assert_eq(wrong_first.earned, 0, "mirror points never fall below 0")

func _test_one_try_and_order(runner: Node) -> void:
	var dealt = _round()
	runner.assert_true(dealt.move_on(), "mirror move on from the first sentence")
	dealt.answer(not _answer_of(dealt))
	runner.assert_true(not dealt.answer(_answer_of(dealt)), "mirror used sentence takes no second answer")
	runner.assert_eq([dealt.answers_given, dealt.earned], [1, 0], "mirror second answer changes nothing")
	runner.assert_eq(dealt.answered, [false, true, false] as Array[bool], "mirror wrong answer uses the sentence")
	var order: Array = []
	order.append([dealt.move_on(), dealt.current])
	dealt.answer(true)
	order.append([dealt.move_on(), dealt.current])
	runner.assert_true(not dealt.is_complete(), "mirror round with one left is unfinished")
	dealt.answer(true)
	order.append([dealt.move_on(), dealt.current])
	runner.assert_eq(order, [[true, 2], [true, 0], [false, 0]], "mirror goes round to the next unanswered sentence")
	runner.assert_true(dealt.is_complete(), "mirror third answer completes the round")
	runner.assert_eq(dealt.section(), dealt.sections[0], "mirror section follows the current sentence")

func _test_bonus(runner: Node) -> void:
	var bonuses = [0, 15, 25, 30].map(func(earned): return RrsMirrorRules.bonus(earned, 30))
	runner.assert_eq(bonuses, [0, 0, 0, 100], "mirror bonus only for all points")

func _test_new_round(runner: Node) -> void:
	var used = _round()
	used.answer(_answer_of(used))
	used.move_on()
	var fresh = _round(1)
	runner.assert_eq([fresh.earned, fresh.answers_given, fresh.current], [0, 0, 0], "mirror new round starts clean")
	runner.assert_eq(fresh.answered, [false, false, false] as Array[bool], "mirror new round has no answers")

func _test_stored_result(runner: Node) -> void:
	var dealt = _round()
	runner.assert_true(not dealt.stores_result(), "mirror round without an answer stores nothing")
	dealt.answer(not _answer_of(dealt))
	runner.assert_true(dealt.stores_result(), "mirror round with an answer stores its result")

func _test_explanations(runner: Node) -> void:
	for answer_is_left in [true, false]:
		var explanations = RrsMirrorExplanations.new()
		var shown: Array = []
		for ii in 3:
			shown.append(explanations.next(answer_is_left))
		runner.assert_eq(shown.map(func(entry): return entry.left), [answer_is_left, not answer_is_left, answer_is_left], "mirror explanation kinds take turns")
		runner.assert_eq(shown.map(func(entry): return entry.first), [true, false, false], "mirror introduction only once")
		explanations.next(answer_is_left)
		explanations.next(answer_is_left)
		explanations.sentence_changed()
		var after = explanations.next(not answer_is_left)
		runner.assert_eq(after, {"left": not answer_is_left, "first": false}, "mirror new sentence starts with its right answer")

func _test_demonstrations(runner: Node) -> void:
	var unfinished = range(12).filter(func(level): return RrsMirrorRules.has_demonstration(level, RrsProgress.NOT_FINISHED))
	runner.assert_eq(unfinished, [0, 2, 4, 8], "mirror demonstration levels")
	for finished in [RrsProgress.FINISHED, RrsProgress.SONG_DUE]:
		var shown = range(12).filter(func(level): return RrsMirrorRules.has_demonstration(level, finished))
		runner.assert_eq(shown, [], "mirror has no demonstration once finished is %d" % finished)
