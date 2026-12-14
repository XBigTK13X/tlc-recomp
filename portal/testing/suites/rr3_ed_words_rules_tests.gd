extends RefCounted

const SEED = 4545
const DRAWS = 400
const LONG_LIST = 12
const SHORT_LIST = 7
const PART_SETS = [[0, 1, 2], [3, 4, 5], [6, 7, 0], [2, 5, 1], [4, 3, 6]]
const TEMPLATE = "Zub %s mib %s, quib %s vask %s. Plok %s!"

func run(runner: Node) -> void:
	_test_new_story(runner)
	_test_story_avoidance(runner)
	_test_shared_history(runner)
	_test_next_sentence(runner)
	_test_choices(runner)
	_test_part_focus(runner)
	_test_correct_part(runner)
	_test_wrong_tries(runner)
	_test_reveal(runner)
	_test_first_feedback(runner)
	_test_second_feedback(runner)
	_test_choose_ignored(runner)
	_test_phrase_focus(runner)
	_test_choose_phrase(runner)
	_test_phrase_after_reveal(runner)
	_test_type_phrase(runner)
	_test_story_segments(runner)
	_test_plain_story(runner)
	_test_story_earned(runner)
	_test_praise(runner)
	_test_level_math(runner)
	_test_determinism(runner)
	_test_no_stories(runner)

func _record(level: int, index: int) -> Dictionary:
	var sentences: Array = []
	for ii in Rr3EdWordsRules.SENTENCE_COUNT:
		sentences.append({"parts": PART_SETS[ii], "phrases": ["zorp%d" % ii, "Blim %d!" % ii]})
	return {"text_id": level * 100 + index, "template": TEMPLATE, "sentences": sentences}

func _words(list_size: int, sentence_parts: Array = []) -> Rr3Words:
	var levels: Array = []
	for level in Rr3EdWordsRules.MAX_LEVEL + 1:
		var stories = range(list_size).map(func(index): return _record(level, index))
		if not sentence_parts.is_empty():
			for story in stories:
				story.sentences[0].parts = sentence_parts
		levels.append(stories)
	return Rr3Words.create({"ed_words_stories": levels})

func _rules(level: int = 0, list_size: int = LONG_LIST, seed_value: int = SEED, history: Array[int] = [], sentence_parts: Array = []) -> Rr3EdWordsRules:
	var rng = RandomNumberGenerator.new()
	rng.seed = seed_value
	return Rr3EdWordsRules.create(level, _words(list_size, sentence_parts), rng, history)

func _asked(sentence_parts: Array = []) -> Rr3EdWordsRules:
	var rules = _rules(0, LONG_LIST, SEED, [], sentence_parts)
	rules.new_story()
	rules.next_sentence()
	return rules

func _wrong_position(rules: Rr3EdWordsRules) -> int:
	return (rules.correct_position + 1) % Rr3EdWordsRules.CHOICE_COUNT

func _miss(rules: Rr3EdWordsRules, count: int) -> void:
	for ii in count:
		rules.choose_part(_wrong_position(rules))

func _answer(rules: Rr3EdWordsRules, misses: int, row: int = 0) -> void:
	_miss(rules, misses)
	if misses < Rr3EdWordsRules.TRY_LIMIT:
		rules.choose_part(rules.correct_position)
	rules.choose_phrase(row)

func _play(misses: Array) -> Rr3EdWordsRules:
	var rules = _rules()
	rules.new_story()
	for count in misses:
		rules.next_sentence()
		_answer(rules, count)
	return rules

func _test_new_story(runner: Node) -> void:
	var rules = _rules(2)
	var seen: Dictionary = {}
	for ii in DRAWS:
		rules.new_story()
		seen[rules.story.text_id] = true
	runner.assert_true(seen.size() == LONG_LIST and seen.keys().all(func(text_id): return int(text_id / 100.0) == 2), "ed words every level story occurs")
	rules.next_sentence()
	_answer(rules, 0)
	rules.next_sentence()
	_miss(rules, 1)
	rules.new_story()
	runner.assert_true(rules.points == 0 and rules.sentence_index == -1 and rules.filled.is_empty()
			and rules.last_feedback == Rr3EdWordsRules.Feedback.NONE, "ed words new story resets")

func _test_story_avoidance(runner: Node) -> void:
	var rules = _rules()
	var picks: Array[int] = []
	var repeated = false
	for ii in DRAWS:
		rules.new_story()
		repeated = repeated or picks.slice(-Rr3EdWordsRules.STORY_HISTORY_SIZE).has(rules.story_index)
		picks.append(rules.story_index)
	runner.assert_true(not repeated, "ed words recent stories are not redrawn")
	var short_rules = _rules(0, SHORT_LIST)
	var short_picks: Array[int] = []
	var short_repeated = false
	for ii in DRAWS:
		short_rules.new_story()
		short_repeated = short_repeated or short_picks.slice(-Rr3EdWordsRules.STORY_HISTORY_SIZE).has(short_rules.story_index)
		short_picks.append(short_rules.story_index)
	runner.assert_true(short_repeated, "ed words short list may repeat")

func _test_shared_history(runner: Node) -> void:
	var history: Array[int] = []
	var rules = _rules(0, LONG_LIST, SEED, history)
	var picks: Array[int] = []
	for ii in Rr3EdWordsRules.STORY_HISTORY_SIZE + 3:
		rules.new_story()
		picks.append(rules.story_index)
	runner.assert_true(history == picks.slice(-Rr3EdWordsRules.STORY_HISTORY_SIZE), "ed words history keeps the last seven")

func _test_next_sentence(runner: Node) -> void:
	var rules = _rules()
	rules.new_story()
	var fresh = true
	var indices: Array = []
	while rules.next_sentence():
		indices.append(rules.sentence_index)
		fresh = fresh and rules.phase == Rr3EdWordsRules.Phase.PART and rules.wrong_tries == 0 and rules.part_focus == 0
		rules.move_part_focus(1)
		_answer(rules, 1)
	runner.assert_true(indices == range(Rr3EdWordsRules.SENTENCE_COUNT) and fresh, "ed words five fresh sentences")
	runner.assert_true(not rules.next_sentence(), "ed words no sixth sentence")

func _test_choices(runner: Node) -> void:
	var rules = _rules()
	var valid = true
	var positions: Dictionary = {}
	for ii in DRAWS:
		rules.new_story()
		rules.next_sentence()
		var sorted_choices = rules.choices.duplicate()
		sorted_choices.sort()
		valid = valid and sorted_choices == PART_SETS[0] and rules.choices[rules.correct_position] == PART_SETS[0][0]
		positions[rules.correct_position] = true
	runner.assert_true(valid, "ed words choices are the three parts")
	runner.assert_true(positions.size() == Rr3EdWordsRules.CHOICE_COUNT, "ed words every position occurs")

func _test_part_focus(runner: Node) -> void:
	var rules = _asked()
	var moves = [rules.move_part_focus(-1), rules.move_part_focus(1), rules.move_part_focus(1)]
	_miss(rules, 1)
	runner.assert_true(moves == [2, 0, 1] and rules.part_focus == 1, "ed words part focus wraps and stays")

func _test_correct_part(runner: Node) -> void:
	var rules = _asked()
	rules.move_phrase_focus(1)
	var outcome = rules.choose_part(rules.correct_position)
	runner.assert_true(outcome == Rr3EdWordsRules.Outcome.CORRECT and rules.phase == Rr3EdWordsRules.Phase.PHRASE
			and rules.points == 0 and rules.phrase_focus == 0, "ed words correct part opens phrases")

func _test_wrong_tries(runner: Node) -> void:
	var rules = _asked()
	var shown = rules.choices.duplicate()
	var outcomes = [rules.choose_part(_wrong_position(rules)), rules.choose_part(_wrong_position(rules))]
	runner.assert_true(outcomes == [Rr3EdWordsRules.Outcome.WRONG, Rr3EdWordsRules.Outcome.WRONG]
			and rules.phase == Rr3EdWordsRules.Phase.PART and rules.choices == shown, "ed words two wrong tries stay on parts")

func _test_reveal(runner: Node) -> void:
	var rules = _asked()
	_miss(rules, 2)
	var outcome = rules.choose_part(_wrong_position(rules))
	runner.assert_true(outcome == Rr3EdWordsRules.Outcome.REVEALED and rules.last_feedback == Rr3EdWordsRules.Feedback.NEEDS_PART
			and rules.feedback_part == PART_SETS[0][0] and rules.phase == Rr3EdWordsRules.Phase.PHRASE, "ed words third wrong reveals")

func _test_first_feedback(runner: Node) -> void:
	var has_part = Rr3EdWordsRules.Feedback.HAS_PART
	var wrong_part = Rr3EdWordsRules.Feedback.WRONG_PART
	var expected = [has_part, has_part, wrong_part, wrong_part, wrong_part, wrong_part, has_part, has_part]
	for part in expected.size():
		var correct = (part + 1) % expected.size()
		var other = (part + 2) % expected.size()
		var rules = _asked([correct, part, other])
		rules.choose_part(rules.choices.find(part))
		runner.assert_true(rules.last_feedback == expected[part] and rules.feedback_part == part, "ed words first feedback for part %d" % part)

func _test_second_feedback(runner: Node) -> void:
	var other = Rr3EdWordsRules.Feedback.NEEDS_OTHER
	var expected = [other, other, Rr3EdWordsRules.Feedback.NEEDS_PLACE, Rr3EdWordsRules.Feedback.NEEDS_TIME,
			Rr3EdWordsRules.Feedback.NEEDS_WAY, Rr3EdWordsRules.Feedback.NEEDS_REASON, other, other]
	for part in expected.size():
		var rules = _asked([part, (part + 1) % expected.size(), (part + 2) % expected.size()])
		_miss(rules, 2)
		runner.assert_true(rules.last_feedback == expected[part] and rules.feedback_part == part, "ed words second feedback for part %d" % part)

func _snapshot(rules: Rr3EdWordsRules) -> Array:
	return [rules.phase, rules.wrong_tries, rules.points, rules.last_feedback, rules.feedback_part, rules.filled.duplicate()]

func _test_choose_ignored(runner: Node) -> void:
	var ignored = Rr3EdWordsRules.Outcome.IGNORED
	var rules = _asked()
	var before = _snapshot(rules)
	runner.assert_true(rules.choose_part(-1) == ignored and rules.choose_part(Rr3EdWordsRules.CHOICE_COUNT) == ignored
			and _snapshot(rules) == before, "ed words choose out of range")
	rules.choose_part(rules.correct_position)
	before = _snapshot(rules)
	runner.assert_true(rules.choose_part(_wrong_position(rules)) == ignored and _snapshot(rules) == before, "ed words choose during phrases")
	rules.choose_phrase(0)
	before = _snapshot(rules)
	runner.assert_true(rules.choose_part(rules.correct_position) == ignored and _snapshot(rules) == before, "ed words choose after filling")

func _test_phrase_focus(runner: Node) -> void:
	var rules = _asked()
	rules.choose_part(rules.correct_position)
	runner.assert_true(rules.phrase_options() == ["zorp0", "Blim 0!"], "ed words phrase options")
	var moves = [rules.move_phrase_focus(-1), rules.move_phrase_focus(1), rules.move_phrase_focus(1)]
	runner.assert_true(moves == [Rr3EdWordsRules.TYPED_ROW, 0, 1], "ed words phrase focus wraps")

func _test_choose_phrase(runner: Node) -> void:
	for misses in Rr3EdWordsRules.TRY_LIMIT:
		for row in Rr3EdWordsRules.TYPED_ROW:
			var rules = _asked()
			_miss(rules, misses)
			rules.choose_part(rules.correct_position)
			var text = rules.phrase_options()[row]
			var chosen = rules.choose_phrase(row)
			var expected = Rr3EdWordsRules.POINTS_BY_WRONG_TRIES[misses]
			runner.assert_true(chosen and rules.filled == [text] and rules.points == expected and rules.earned_points() == expected
					and rules.phase == Rr3EdWordsRules.Phase.FILLED, "ed words phrase %d after %d misses" % [row, misses])
	var rules = _asked()
	rules.choose_part(rules.correct_position)
	var before = _snapshot(rules)
	runner.assert_true(not rules.choose_phrase(-1) and not rules.choose_phrase(Rr3EdWordsRules.TYPED_ROW)
			and _snapshot(rules) == before, "ed words phrase row out of range")

func _test_phrase_after_reveal(runner: Node) -> void:
	var chosen = _asked()
	_miss(chosen, Rr3EdWordsRules.TRY_LIMIT)
	var typed = _asked()
	_miss(typed, Rr3EdWordsRules.TRY_LIMIT)
	runner.assert_true(chosen.choose_phrase(1) and chosen.filled == ["Blim 0!"] and chosen.points == 0, "ed words chosen after reveal")
	runner.assert_true(typed.type_phrase("glorp") and typed.filled == ["glorp"] and typed.points == 0, "ed words typed after reveal")

func _test_type_phrase(runner: Node) -> void:
	var rules = _asked()
	var early = rules.type_phrase("glorp")
	rules.choose_part(rules.correct_position)
	var long_refused = not rules.type_phrase("z".repeat(Rr3EdWordsRules.TYPED_LIMIT + 1))
	var accepted = rules.type_phrase("Zib, ZOB?! " + "q".repeat(Rr3EdWordsRules.TYPED_LIMIT - 11))
	runner.assert_true(not early and long_refused and accepted and rules.filled[0].begins_with("Zib, ZOB?! ")
			and rules.filled[0].length() == Rr3EdWordsRules.TYPED_LIMIT and rules.points == 2, "ed words typed phrase kept as is")
	runner.assert_true(not rules.type_phrase("again"), "ed words typing after filling")
	var empty_rules = _asked()
	empty_rules.choose_part(empty_rules.correct_position)
	runner.assert_true(empty_rules.type_phrase("") and empty_rules.filled == [""], "ed words empty text accepted")

func _test_story_segments(runner: Node) -> void:
	var rules = _play([0])
	var segments = rules.story_segments()
	var kinds = segments.map(func(segment): return segment.kind)
	var text = Rr3EdWordsRules.Segment.TEXT
	var blank = Rr3EdWordsRules.Segment.BLANK
	runner.assert_true(kinds == [text, Rr3EdWordsRules.Segment.PHRASE, text, blank, text, blank, text, blank, text, blank, text],
			"ed words segment kinds")
	runner.assert_true(segments[0].text == "Zub " and segments[1].text == "zorp0" and segments[3].text == Rr3EdWordsRules.BLANK
			and segments[10].text == "!", "ed words segment text")

func _test_plain_story(runner: Node) -> void:
	var rules = _play([0, 0, 0, 0, 0])
	runner.assert_true(rules.plain_story() == "Zub zorp0 mib zorp1, quib zorp2 vask zorp3. Plok zorp4!", "ed words plain story")

func _test_story_earned(runner: Node) -> void:
	var rules = _play([0, 1, 0, 1])
	var early = rules.story_earned()
	rules.next_sentence()
	_answer(rules, 0)
	runner.assert_true(not early and rules.story_earned() and rules.points == Rr3EdWordsRules.TARGET_POINTS, "ed words story earned at ten")
	runner.assert_true(not _play([0, 0, 2, 0, 0]).story_earned(), "ed words nine points do not earn")

func _test_praise(runner: Node) -> void:
	for level in Rr3EdWordsRules.MAX_LEVEL + 1:
		var rules = _rules(level)
		var poses: Dictionary = {}
		var praise_words: Dictionary = {}
		for ii in DRAWS:
			poses[rules.praise_pose()] = true
			praise_words[rules.praise_word()] = true
		var pose_keys = poses.keys()
		pose_keys.sort()
		runner.assert_true(pose_keys == range(2 * level + 2), "ed words praise poses at level %d" % level)
		runner.assert_true(praise_words.size() == Rr3EdWordsRules.PRAISE_WORD_COUNT and praise_words.has(0)
				and praise_words.has(Rr3EdWordsRules.PRAISE_WORD_COUNT - 1), "ed words praise words")

func _test_level_math(runner: Node) -> void:
	var levels = range(Rr3EdWordsRules.MAX_LEVEL + 1)
	runner.assert_true(levels.map(Rr3EdWordsRules.next_level) == [1, 2, 3, 3], "ed words next level")
	runner.assert_true(levels.map(Rr3EdWordsRules.deadline_variant) == [1, 2, 3, 4], "ed words deadline variant")
	runner.assert_true(not Rr3EdWordsRules.deadline_due(6) and Rr3EdWordsRules.deadline_due(7) and Rr3EdWordsRules.deadline_due(8), "ed words deadline due")

func _trace(seed_value: int) -> Array:
	var rules = _rules(0, LONG_LIST, seed_value)
	var trace: Array = []
	for ii in LONG_LIST:
		rules.new_story()
		trace.append(rules.story_index)
		while rules.next_sentence():
			trace.append(rules.choices.duplicate())
			_answer(rules, 0)
	return trace

func _test_determinism(runner: Node) -> void:
	runner.assert_true(_trace(SEED) == _trace(SEED) and _trace(SEED) != _trace(SEED + 1), "ed words seed determines the game")

func _test_no_stories(runner: Node) -> void:
	var rules = _rules(0, 0)
	runner.assert_true(not rules.new_story() and not rules.next_sentence(), "ed words no stories")
