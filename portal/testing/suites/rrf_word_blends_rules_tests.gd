extends RefCounted

const Verdict = RrfWordBlendsRules.Verdict
const NOTHING = RrfWordBlendsRules.NOTHING

const SEED = 32
const DEALS = 300
const GROUP_COUNT = 6
const WORD_COUNT = 3
const LEVEL_COUNT = 3
const PLACE_COUNT = 3
const BLENDS = ["ab", "cd", "ef", "gh", "ij", "kl"]
const QUESTIONS = ["ask0", "ask1", "ask2", "ask3"]
const PRAISE_COUNT = 8

func run(runner: Node) -> void:
	_test_groups(runner)
	_test_answer_place(runner)
	_test_words(runner)
	_test_blends(runner)
	_test_choose(runner)
	_test_settle(runner)
	_test_letters(runner)
	_test_questions(runner)
	_test_reward(runner)
	_test_explanation(runner)
	_test_speeches(runner)
	_test_resolve(runner)

func _word(level: int, group: int, index: int) -> Dictionary:
	var name = "%d_%d_%d" % [level, group, index]
	var choices: Array = []
	for ii in PLACE_COUNT:
		var blend = (group + ii) % GROUP_COUNT
		choices.append({"blend": float(blend), "clip": "choice%d_%s" % [ii, name]})
	var before = "" if level == 1 else "mn"
	var after = "" if level == 2 else "op"
	return {"word": before + BLENDS[group] + after, "before": before, "after": after, "clip": "word_" + name, "choices": choices}

func _table() -> Dictionary:
	var blends: Array = BLENDS.map(func(blend): return {"blend": blend, "figure": "figure_" + blend})
	var words: Array = []
	var wrong_answers: Array = []
	for level in range(1, LEVEL_COUNT + 1):
		var groups: Array = []
		for group in GROUP_COUNT:
			groups.append(range(WORD_COUNT).map(func(index): return _word(level, group, index)))
		words.append(groups)
		wrong_answers.append([
			[["owl", "no"], ["owl", "first%d" % level], ["owl", "word"]],
			[["owl", "no"], ["owl", "second%d" % level], ["owl", "word"]],
		])
	return {
		"blends": blends,
		"words": words,
		"questions": QUESTIONS,
		"praise": {"turn": "turn", "clips": range(PRAISE_COUNT).map(func(index): return "praise%d" % index), "turn_back": "back", "second": ["again", "more"]},
		"wrong_answers": wrong_answers,
		"rewards": [{}, {}, {}, {}],
	}

func _rules(level: int = 1) -> RrfWordBlendsRules:
	var random_pick = RrfRandomPick.new()
	random_pick.random.seed = SEED
	var random = RandomNumberGenerator.new()
	random.seed = SEED
	var rules = RrfWordBlendsRules.create(_table(), random_pick, random)
	rules.deal(level)
	return rules

func _group_of(rules: RrfWordBlendsRules) -> int:
	return rules.blend_at(rules.answer_place())

func _wrong_place(rules: RrfWordBlendsRules) -> int:
	return (rules.answer_place() + 1) % PLACE_COUNT

func _is_fresh(history: Array, window: int) -> bool:
	for ii in history.size():
		if history.slice(maxi(0, ii - window), ii).has(history[ii]):
			return false
	return true

func _distinct(values: Array) -> int:
	var seen = {}
	for value in values:
		seen[value] = true
	return seen.size()

func _test_groups(runner: Node) -> void:
	var rules = _rules()
	var groups: Array = []
	for ii in DEALS:
		rules.deal(1)
		groups.append(_group_of(rules))
	runner.assert_true(_is_fresh(groups, 4), "R1 a group never equals one of the last four")
	runner.assert_true(_distinct(groups) == GROUP_COUNT, "R1 every group comes")

func _test_answer_place(runner: Node) -> void:
	var rules = _rules()
	var places: Array = [rules.answer_place()]
	for ii in DEALS:
		rules.deal(1)
		places.append(rules.answer_place())
	runner.assert_true(_is_fresh(places, 2), "R2 the answer place never equals one of the last two")
	runner.assert_true(_distinct(places) == PLACE_COUNT, "R2 every place comes")

func _test_words(runner: Node) -> void:
	for level in range(1, LEVEL_COUNT + 1):
		var rules = _rules(level)
		var clips: Array = []
		var repeated = false
		var last_of_group = {}
		for ii in DEALS:
			rules.deal(level)
			var clip: String = rules.word()["clip"]
			var group = _group_of(rules)
			repeated = repeated or last_of_group.get(group, "") == clip
			last_of_group[group] = clip
			clips.append(clip)
		runner.assert_true(clips.all(func(clip): return clip.begins_with("word_%d_" % level)), "R3 level %d chooses the words" % level)
		runner.assert_true(_distinct(clips) == GROUP_COUNT * WORD_COUNT, "R3 every word of level %d comes" % level)
		runner.assert_true(repeated, "R3 the same word can come twice at level %d" % level)

func _test_blends(runner: Node) -> void:
	var rules = _rules()
	var right_stands = true
	var all_shown = true
	var moved_stands_first = true
	for ii in DEALS:
		rules.deal(1)
		var choices: Array = rules.word()["choices"]
		var shown: Array = range(PLACE_COUNT).map(func(place): return rules.blend_at(place))
		var answer = rules.answer_place()
		right_stands = right_stands and shown[answer] == int(choices[0]["blend"])
		var expected: Array = choices.map(func(choice): return int(choice["blend"]))
		var sorted_shown = shown.duplicate()
		sorted_shown.sort()
		var sorted_expected = expected.duplicate()
		sorted_expected.sort()
		all_shown = all_shown and sorted_shown == sorted_expected
		if answer != 0:
			moved_stands_first = moved_stands_first and shown[0] == expected[answer] and shown[3 - answer] == expected[3 - answer]
	runner.assert_true(right_stands, "R4 the right blend stands at the answer place")
	runner.assert_true(all_shown, "R4 the three blends are the word's choices")
	runner.assert_true(moved_stands_first, "R4 the one moved away stands at place 0")

func _test_choose(runner: Node) -> void:
	var rules = _rules()
	var answer = rules.answer_place()
	var wrong = _wrong_place(rules)
	runner.assert_true(rules.chosen() == NOTHING and range(PLACE_COUNT).all(func(place): return rules.is_open(place)), "R5 all places open and nothing chosen")
	runner.assert_true(rules.choose(wrong) == Verdict.WRONG and rules.chosen() == wrong and not rules.is_open(wrong), "R5 a wrong place is chosen and closed")
	runner.assert_true(rules.choose(answer) == Verdict.REFUSED and rules.chosen() == wrong and rules.is_open(answer), "R5 refused while something is chosen")
	rules.settle()
	runner.assert_true(rules.choose(wrong) == Verdict.REFUSED and rules.chosen() == NOTHING, "R5 refused on a closed place")
	runner.assert_true(rules.choose(answer) == Verdict.RIGHT and rules.chosen() == answer, "R5 the right place")

func _test_settle(runner: Node) -> void:
	var rules = _rules()
	var wrong = _wrong_place(rules)
	rules.choose(wrong)
	rules.settle()
	runner.assert_true(rules.chosen() == NOTHING and not rules.is_open(wrong), "R6 settle clears the choice and keeps the place closed")
	rules.deal(1)
	runner.assert_true(range(PLACE_COUNT).all(func(place): return rules.is_open(place)), "R6 the next deal opens all places")

func _test_letters(runner: Node) -> void:
	for level in range(1, LEVEL_COUNT + 1):
		var rules = _rules(level)
		runner.assert_true(rules.letters().is_empty(), "R7 no letters without a choice")
		var wrong = _wrong_place(rules)
		rules.choose(wrong)
		var letters = rules.letters()
		var spelled = "".join(letters.map(func(entry): return entry["letter"]))
		var marked = "".join(letters.filter(func(entry): return entry["is_blend"]).map(func(entry): return entry["letter"]))
		var word: Dictionary = rules.word()
		var blend: String = BLENDS[rules.blend_at(wrong)]
		runner.assert_true(spelled == word["before"] + blend + word["after"], "R7 the chosen blend at the right blend's position, level %d" % level)
		runner.assert_true(marked == blend and marked.length() == 2, "R7 exactly two letters marked, level %d" % level)
		rules.settle()
		runner.assert_true(rules.letters().is_empty(), "R7 no letters after settle")

func _test_questions(runner: Node) -> void:
	var rules = _rules()
	var numbers: Array = [rules.question()]
	var finished: Array = []
	for ii in 4:
		finished.append(rules.finish_word())
		numbers.append(rules.question())
	runner.assert_true(numbers == [0, 1, 2, 3, 0], "R8 the question runs from 0 to 3 and returns to 0")
	runner.assert_true(finished == [false, false, false, true], "R8 the fourth word finishes the round")

func _test_reward(runner: Node) -> void:
	var rules = _rules()
	runner.assert_true(range(4).map(func(rounds): return rules.reward_index(rounds)) == [0, 1, 2, 3], "R9 the first four rewards are the round number")
	var picked: Array = range(DEALS).map(func(ii): return rules.reward_index(4 + ii))
	runner.assert_true(_is_fresh(picked, 3) and _distinct(picked) == 4, "R9 later rewards cycle through four different ones")

func _test_explanation(runner: Node) -> void:
	var rules = _rules()
	rules.explained(1)
	runner.assert_true(not rules.needs_explanation(1), "R10 the explained level needs none")
	runner.assert_true(rules.needs_explanation(2) and rules.needs_explanation(2), "R10 a new level needs one until explained")
	rules.explained(2)
	runner.assert_true(not rules.needs_explanation(2) and rules.needs_explanation(1), "R10 explained remembers the new level")

func _test_speeches(runner: Node) -> void:
	var rules = _rules()
	for ii in QUESTIONS.size():
		var asked = rules.resolve(rules.asking_speech())
		runner.assert_true(asked == [["owl", QUESTIONS[ii]], ["owl", rules.word()["clip"]]], "R11 asking uses question %d and the word" % ii)
		rules.finish_word()
	var praised: Array = []
	var stands_between = true
	for ii in DEALS:
		var speech = rules.answer_speech(Verdict.RIGHT)
		stands_between = stands_between and speech.size() == 3 and speech[0] == ["owl", "turn"] and speech[2] == ["owl", "back"]
		praised.append(speech[1][1])
	runner.assert_true(stands_between, "R11 praise stands between the turns")
	runner.assert_true(_is_fresh(praised, 4) and _distinct(praised) == PRAISE_COUNT, "R11 eight praises, none of the last four")
	for level in range(1, LEVEL_COUNT + 1):
		rules.deal(level)
		var wrong_lines: Array = range(6).map(func(ii): return rules.answer_speech(Verdict.WRONG)[1][1])
		runner.assert_true(_is_fresh(wrong_lines, 1) and _distinct(wrong_lines) == 2, "R11 the two wrong speeches alternate at level %d" % level)
		runner.assert_true(wrong_lines.all(func(clip): return clip.ends_with(str(level))), "R11 level %d chooses the wrong clips" % level)
	runner.assert_true(rules.answer_speech(Verdict.REFUSED).is_empty(), "R11 a refused choice says nothing")

func _test_resolve(runner: Node) -> void:
	var rules = _rules()
	var moved_with_blend = true
	var word_replaced = true
	for ii in DEALS:
		rules.deal(1)
		var place = ii % PLACE_COUNT
		rules.choose(place)
		var speech: Array = [["owl", "word"], ["helper", "choice"], ["owl", "other"]]
		var resolved = rules.resolve(speech)
		var choice: Dictionary = rules.word()["choices"].filter(func(entry): return int(entry["blend"]) == rules.blend_at(place))[0]
		word_replaced = word_replaced and resolved[0][1] == rules.word()["clip"] and resolved[2][1] == "other" and speech[0][1] == "word"
		moved_with_blend = moved_with_blend and resolved[1] == ["helper", choice["clip"]]
	runner.assert_true(word_replaced, "R12 the word marker is replaced without touching the source")
	runner.assert_true(moved_with_blend, "R12 the choice clip moves with its blend")
