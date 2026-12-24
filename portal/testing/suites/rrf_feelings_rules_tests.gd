extends RefCounted

const SEED = 5
const DEALS = 200
const START = Vector2i(306, 274)

func run(runner: Node) -> void:
	_test_classes(runner)
	_test_deals(runner)
	_test_cycles(runner)
	_test_right(runner)
	_test_questions(runner)
	_test_answers(runner)
	_test_hand(runner)

func _table() -> Dictionary:
	return {
		"classes": [[6, 5, 0, 1], [3, 4, 2]], "solved_for_class_two": 2,
		"question_openings": _ids("o", 2) + [""] + _ids("o", 6),
		"question_requests": _ids("q", 3), "ask_again": "again",
		"names": _ids("n", 7), "descriptions": [_ids("a", 7), _ids("b", 7)],
		"wrong_openings": ["w0", "w1"], "wrong_describes": "describes", "wrong_names": "shows",
		"right": [{"before": "r0", "after": "r1"}, {"before": "r2", "after": ""}],
	}

func _ids(prefix: String, count: int) -> Array:
	return range(count).map(func(index): return prefix + str(index))

func _rules(seed_value: int = SEED) -> RrfFeelingsRules:
	var random_pick = RrfRandomPick.new()
	random_pick.random.seed = seed_value
	return RrfFeelingsRules.create(_table(), random_pick, random_pick.random)

func _feelings(rules: RrfFeelingsRules) -> Array:
	return range(3).map(func(figure): return rules.feeling_at(figure))

func _test_classes(runner: Node) -> void:
	var classes = [0, 1, 2, 9].map(func(solved): return RrfFeelingsRules.feeling_class(solved, 2))
	runner.assert_true(classes == [0, 0, 1, 1], "the first class below two solved " + str(classes))

func _test_deals(runner: Node) -> void:
	for solved in [0, 2]:
		var members: Array = _table().classes[0 if solved == 0 else 1]
		var seen: Dictionary = {}
		var orders: Dictionary = {}
		var is_sound = true
		for ii in DEALS:
			var rules = _rules(ii)
			rules.deal(solved)
			var feelings = _feelings(rules)
			orders[str(feelings)] = true
			for feeling in feelings:
				seen[feeling] = true
				is_sound = is_sound and members.has(feeling) and feelings.count(feeling) == 1
		runner.assert_true(is_sound and seen.size() == members.size(), "three different feelings of the class, all of it comes")
		if solved == 2:
			runner.assert_true(orders.size() == 6, "every order of the second class comes " + str(orders.size()))

func _test_cycles(runner: Node) -> void:
	var rules = _rules()
	var positions: Array = []
	var forms: Array = []
	for ii in 9:
		rules.deal(0)
		positions.append(rules.wanted_figure())
		forms.append(rules.question_clips()[-1].left(1))
	var first = positions.slice(0, 3)
	var sorted = first.duplicate()
	sorted.sort()
	runner.assert_true(sorted == [0, 1, 2] and positions.slice(3, 6) == first and positions.slice(6) == first, "the position runs through all three in order " + str(positions))
	runner.assert_true(range(8).all(func(index): return forms[index] != forms[index + 1]), "the form alternates " + str(forms))

func _test_right(runner: Node) -> void:
	var rules = _rules()
	rules.deal(0)
	var wanted = rules.wanted_figure()
	runner.assert_true(range(3).map(func(figure): return rules.is_right(figure)).count(true) == 1 and rules.is_right(wanted), "only the wanted figure is right")
	var former = _feelings(rules)
	var other = (wanted + 1) % 3
	rules.remove(other)
	former[other] = -1
	runner.assert_true(_feelings(rules) == former, "a removed figure has no feeling, the others stay")

func _test_questions(runner: Node) -> void:
	var rules = _rules()
	var sizes: Dictionary = {}
	for ii in DEALS:
		rules.deal(2)
		var wanted = str(rules.feeling_at(rules.wanted_figure()))
		var clips = rules.question_clips()
		sizes[clips.size()] = true
		var is_sound = clips[-1].substr(1) == wanted and clips[-2].begins_with("q") and (clips.size() == 2 or clips[0].begins_with("o"))
		var again = rules.ask_again_clips()
		if not is_sound or again != ["again", clips[-1]]:
			runner.assert_true(false, "question " + str(clips) + " again " + str(again))
			return
	runner.assert_true(sizes.keys().all(func(size): return size in [2, 3]) and sizes.size() == 2, "the empty opening is left out " + str(sizes.keys()))

func _test_answers(runner: Node) -> void:
	var rules = _rules()
	var right_sizes: Dictionary = {}
	var endings: Dictionary = {}
	for ii in DEALS:
		rules.deal(0)
		var wanted = rules.wanted_figure()
		var wanted_name = "n" + str(rules.feeling_at(wanted))
		var description = rules.question_clips()[-1]
		var right = rules.answer_clips(wanted)
		right_sizes[right.size()] = true
		if right[1] != wanted_name or not right[0] in ["r0", "r2"]:
			runner.assert_true(false, "right " + str(right))
			return
		var clicked = (wanted + 1) % 3
		var wrong = rules.answer_clips(clicked)
		endings[wrong[2]] = true
		var last = description if wrong[2] == "describes" else wanted_name
		if wrong.size() != 4 or wrong[1] != "n" + str(rules.feeling_at(clicked)) or wrong[3] != last or not wrong[0] in ["w0", "w1"]:
			runner.assert_true(false, "wrong " + str(wrong))
			return
	runner.assert_true(right_sizes.size() == 2 and endings.size() == 2, "both right and both wrong forms come")

func _test_hand(runner: Node) -> void:
	var moves = [Vector2i(94, 329), Vector2i(285, 282), Vector2i(461, 248)].map(func(goal): return RrfFeelingsRules.hand_step(START, goal))
	runner.assert_true(moves == [Vector2i(-21, 5), Vector2i(-2, 0), Vector2i(15, -2)], "a tenth of the way toward zero " + str(moves))
