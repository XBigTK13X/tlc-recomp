extends RefCounted

const SEED = 3232
const DRAWS = 400
const LONG_LIST = 12
const SHORT_LIST = 7
const CHOSEN_PARTS = [[2, 1, 0], [3, 4, 5]]
const CORRECT_PARTS = [0, 1, 2]

func run(runner: Node) -> void:
	_test_new_story(runner)
	_test_story_avoidance(runner)
	_test_shared_history(runner)
	_test_next_question(runner)
	_test_question_kind(runner)
	_test_choices(runner)
	_test_order_parts(runner)
	_test_move_focus(runner)
	_test_correct_points(runner)
	_test_order_wrong(runner)
	_test_order_reveal(runner)
	_test_ending_wrong(runner)
	_test_ending_feedback(runner)
	_test_ending_reveal(runner)
	_test_choose_ignored(runner)
	_test_story_earned(runner)
	_test_level_math(runner)
	_test_determinism(runner)
	_test_no_stories(runner)

func _sentence(label: String, parts: Array) -> Dictionary:
	return {"text": label, "parts": parts}

func _record(level: int, index: int) -> Dictionary:
	var sentences: Array = []
	var wrong: Array = []
	for ii in Rr3SneakPeekRules.QUESTION_COUNT:
		sentences.append(_sentence("zorp%d" % ii, CORRECT_PARTS))
		wrong.append([_sentence("quib%d" % ii, CHOSEN_PARTS[0]), _sentence("vask%d" % ii, CHOSEN_PARTS[1])])
	return {"text_id": level * 100 + index, "story_text": "Mib%d." % index, "set": index % 4, "cartoon": index % 10 + 1, "sentences": sentences, "wrong": wrong}

func _words(list_size: int) -> Rr3Words:
	var levels: Array = []
	for level in Rr3SneakPeekRules.MAX_LEVEL + 1:
		levels.append(range(list_size).map(func(index): return _record(level, index)))
	return Rr3Words.create({"peek_stories": levels})

func _rules(level: int = 0, list_size: int = LONG_LIST, seed_value: int = SEED, history: Array[int] = []) -> Rr3SneakPeekRules:
	var rng = RandomNumberGenerator.new()
	rng.seed = seed_value
	return Rr3SneakPeekRules.create(level, _words(list_size), rng, history)

func _asked(question: int = 0) -> Rr3SneakPeekRules:
	var rules = _rules()
	rules.new_story()
	for ii in question + 1:
		rules.next_question()
	return rules

func _wrong_position(rules: Rr3SneakPeekRules) -> int:
	return (rules.correct_position + 1) % Rr3SneakPeekRules.CHOICE_COUNT

func _miss(rules: Rr3SneakPeekRules, times: int) -> Rr3SneakPeekRules.Outcome:
	var outcome = Rr3SneakPeekRules.Outcome.IGNORED
	for ii in times:
		outcome = rules.choose(_wrong_position(rules))
	return outcome

func _test_new_story(runner: Node) -> void:
	var rules = _rules(2)
	var seen = {}
	var reset = true
	for ii in DRAWS:
		reset = reset and rules.new_story()
		reset = reset and rules.points == 0 and rules.question_index == -1 and rules.last_feedback == Rr3SneakPeekRules.Feedback.NONE
		reset = reset and rules.story.text_id == 200 + rules.story_index
		seen[rules.story_index] = true
		rules.next_question()
		rules.choose(rules.correct_position)
		rules.next_question()
		_miss(rules, 1)
	runner.assert_true(reset, "peek new story resets")
	runner.assert_true(seen.size() == LONG_LIST, "peek every story occurs")

func _test_story_avoidance(runner: Node) -> void:
	var rules = _rules()
	var drawn: Array[int] = []
	var repeated = false
	for ii in DRAWS:
		rules.new_story()
		repeated = repeated or drawn.slice(-Rr3SneakPeekRules.STORY_HISTORY_SIZE).has(rules.story_index)
		drawn.append(rules.story_index)
	runner.assert_true(not repeated, "peek recent stories are not drawn again")
	var short_rules = _rules(0, SHORT_LIST)
	var recent_repeated = false
	var previous = -1
	for ii in DRAWS:
		short_rules.new_story()
		recent_repeated = recent_repeated or short_rules.story_index == previous
		previous = short_rules.story_index
	runner.assert_true(recent_repeated, "peek short list allows any story")

func _test_shared_history(runner: Node) -> void:
	var history: Array[int] = []
	var first = _rules(0, LONG_LIST, SEED, history)
	var drawn: Array[int] = []
	for ii in Rr3SneakPeekRules.STORY_HISTORY_SIZE + 2:
		first.new_story()
		drawn.append(first.story_index)
	runner.assert_true(history == drawn.slice(-Rr3SneakPeekRules.STORY_HISTORY_SIZE), "peek history holds the last seven")
	var second = _rules(3, LONG_LIST, SEED + 1, history)
	var recent = history.duplicate()
	second.new_story()
	runner.assert_true(not recent.has(second.story_index) and history.back() == second.story_index, "peek history is shared")

func _test_next_question(runner: Node) -> void:
	var rules = _rules()
	rules.new_story()
	var ordered = true
	for ii in Rr3SneakPeekRules.QUESTION_COUNT:
		ordered = ordered and rules.next_question() and rules.question_index == ii
		ordered = ordered and rules.wrong_tries == 0 and rules.focus == 0
		_miss(rules, 1)
	runner.assert_true(ordered, "peek questions run in order and reset")
	runner.assert_true(not rules.next_question() and not rules.next_question(), "peek no sixth question")

func _test_question_kind(runner: Node) -> void:
	var rules = _rules()
	rules.new_story()
	var kinds: Array = []
	while rules.next_question():
		kinds.append(rules.question_kind())
	var order = Rr3SneakPeekRules.Kind.ORDER
	runner.assert_true(kinds == [order, order, order, order, Rr3SneakPeekRules.Kind.ENDING], "peek question kinds")

func _test_choices(runner: Node) -> void:
	var rules = _rules()
	var positions = {}
	var complete = true
	for ii in DRAWS:
		rules.new_story()
		rules.next_question()
		var texts = rules.choices.map(func(choice): return choice.text)
		complete = complete and texts[rules.correct_position] == "zorp0"
		texts.sort()
		complete = complete and texts == ["quib0", "vask0", "zorp0"]
		positions[rules.correct_position] = true
	runner.assert_true(complete, "peek choices hold each version once")
	runner.assert_true(positions.size() == Rr3SneakPeekRules.CHOICE_COUNT, "peek every correct position occurs")

func _test_order_parts(runner: Node) -> void:
	runner.assert_true(_asked().order_parts() == Array(CORRECT_PARTS, TYPE_INT, "", null), "peek order parts")

func _test_move_focus(runner: Node) -> void:
	var rules = _asked()
	runner.assert_true(rules.move_focus(-1) == 2 and rules.move_focus(1) == 0, "peek focus wraps")

func _test_correct_points(runner: Node) -> void:
	for misses in Rr3SneakPeekRules.TRY_LIMIT:
		var rules = _asked()
		_miss(rules, misses)
		var outcome = rules.choose(rules.correct_position)
		var expected: int = Rr3SneakPeekRules.POINTS_BY_WRONG_TRIES[misses]
		runner.assert_true(outcome == Rr3SneakPeekRules.Outcome.CORRECT and rules.points == expected
				and rules.earned_points() == expected and rules.focus == rules.correct_position, "peek points after %d misses" % misses)

func _test_order_wrong(runner: Node) -> void:
	var rules = _asked()
	var matched = true
	for ii in Rr3SneakPeekRules.TRY_LIMIT - 1:
		var position = _wrong_position(rules)
		matched = matched and rules.choose(position) == Rr3SneakPeekRules.Outcome.WRONG
		matched = matched and rules.last_feedback == Rr3SneakPeekRules.Feedback.CHOSEN_ORDER
		matched = matched and Array(rules.feedback_parts) == rules.choices[position].parts
	runner.assert_true(matched and rules.points == 0, "peek wrong order shows the chosen order")

func _test_order_reveal(runner: Node) -> void:
	var rules = _asked()
	var outcome = _miss(rules, Rr3SneakPeekRules.TRY_LIMIT)
	runner.assert_true(outcome == Rr3SneakPeekRules.Outcome.REVEALED and rules.last_feedback == Rr3SneakPeekRules.Feedback.CORRECT_ORDER
			and rules.feedback_parts == rules.order_parts() and rules.points == 0, "peek third wrong order reveals")

func _test_ending_wrong(runner: Node) -> void:
	var rules = _asked(Rr3SneakPeekRules.ORDER_QUESTION_COUNT)
	var matched = true
	for ii in Rr3SneakPeekRules.TRY_LIMIT - 1:
		var position = _wrong_position(rules)
		matched = matched and rules.choose(position) == Rr3SneakPeekRules.Outcome.WRONG
		matched = matched and rules.last_feedback == Rr3SneakPeekRules.ending_feedback(rules.choices[position].parts)
	runner.assert_true(matched, "peek wrong ending feedback")

func _test_ending_feedback(runner: Node) -> void:
	var no_who = Rr3SneakPeekRules.Feedback.NO_WHO
	runner.assert_true(Rr3SneakPeekRules.ending_feedback([1, 2]) == no_who and Rr3SneakPeekRules.ending_feedback([2, 3]) == no_who, "peek ending without who")
	runner.assert_true(Rr3SneakPeekRules.ending_feedback([0, 2, 3]) == Rr3SneakPeekRules.Feedback.NO_VERB, "peek ending without verb")
	var every_verb = Rr3SneakPeekRules.VERB_PARTS.all(func(verb):
		return Rr3SneakPeekRules.ending_feedback([verb, 0]) == Rr3SneakPeekRules.Feedback.WRONG_ORDER)
	runner.assert_true(every_verb, "peek ending wrong order")

func _test_ending_reveal(runner: Node) -> void:
	var rules = _asked(Rr3SneakPeekRules.ORDER_QUESTION_COUNT)
	var outcome = _miss(rules, Rr3SneakPeekRules.TRY_LIMIT)
	runner.assert_true(outcome == Rr3SneakPeekRules.Outcome.REVEALED
			and rules.last_feedback == Rr3SneakPeekRules.Feedback.CORRECT_SENTENCE, "peek third wrong ending reveals")

func _snapshot(rules: Rr3SneakPeekRules) -> Array:
	return [rules.focus, rules.wrong_tries, rules.points, rules.last_feedback, rules.feedback_parts.duplicate(), rules.earned_points()]

func _test_choose_ignored(runner: Node) -> void:
	var ignored = Rr3SneakPeekRules.Outcome.IGNORED
	var rules = _asked()
	var before = _snapshot(rules)
	runner.assert_true(rules.choose(-1) == ignored and rules.choose(Rr3SneakPeekRules.CHOICE_COUNT) == ignored
			and _snapshot(rules) == before, "peek choose out of range")
	rules.choose(rules.correct_position)
	before = _snapshot(rules)
	runner.assert_true(rules.choose(_wrong_position(rules)) == ignored and rules.choose(rules.correct_position) == ignored
			and _snapshot(rules) == before, "peek choose after correct")
	rules.next_question()
	_miss(rules, Rr3SneakPeekRules.TRY_LIMIT)
	before = _snapshot(rules)
	runner.assert_true(rules.choose(rules.correct_position) == ignored and _snapshot(rules) == before, "peek choose after reveal")

func _play(misses: Array) -> Rr3SneakPeekRules:
	var rules = _rules()
	rules.new_story()
	for count in misses:
		rules.next_question()
		_miss(rules, count)
		rules.choose(rules.correct_position)
	return rules

func _test_story_earned(runner: Node) -> void:
	var rules = _play([0, 1, 0, 1])
	var early = rules.story_earned()
	rules.next_question()
	rules.choose(rules.correct_position)
	runner.assert_true(not early and rules.story_earned() and rules.points == Rr3SneakPeekRules.TARGET_POINTS, "peek story earned at ten")
	runner.assert_true(not _play([0, 0, 2, 0, 0]).story_earned(), "peek nine points do not earn")

func _test_level_math(runner: Node) -> void:
	var levels = range(Rr3SneakPeekRules.MAX_LEVEL + 1)
	runner.assert_true(levels.map(Rr3SneakPeekRules.next_level) == [1, 2, 3, 3], "peek next level")
	runner.assert_true(levels.map(Rr3SneakPeekRules.deadline_variant) == [1, 2, 3, 4], "peek deadline variant")
	runner.assert_true(not Rr3SneakPeekRules.deadline_due(6) and Rr3SneakPeekRules.deadline_due(7) and Rr3SneakPeekRules.deadline_due(8), "peek deadline due")

func _trace(seed_value: int) -> Array:
	var rules = _rules(0, LONG_LIST, seed_value)
	var trace: Array = []
	for ii in LONG_LIST:
		rules.new_story()
		trace.append(rules.story_index)
		while rules.next_question():
			trace.append(rules.choices.map(func(choice): return choice.text))
	return trace

func _test_determinism(runner: Node) -> void:
	runner.assert_true(_trace(SEED) == _trace(SEED) and _trace(SEED) != _trace(SEED + 1), "peek seed determines the game")

func _test_no_stories(runner: Node) -> void:
	var rules = _rules(0, 0)
	runner.assert_true(not rules.new_story() and not rules.next_question(), "peek no stories")
