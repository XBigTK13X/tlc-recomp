extends RefCounted

const SEED = 2828
const DRAWS = 400
const LONG_LIST = 12
const SHORT_LIST = 3
const PICTURES = [11, 4, 17, 2]
const SIZES = [1, 3, 2]
const PARTS = [0, 2, 3]

func run(runner: Node) -> void:
	_test_new_story(runner)
	_test_story_avoidance(runner)
	_test_shared_history(runner)
	_test_next_sentence(runner)
	_test_target_spread(runner)
	_test_groups(runner)
	_test_phrase_text(runner)
	_test_toggle_phrase(runner)
	_test_toggle_word(runner)
	_test_toggle_rejected(runner)
	_test_submit_correct(runner)
	_test_wrong_first(runner)
	_test_wrong_second(runner)
	_test_reveal(runner)
	_test_nothing_chosen(runner)
	_test_wrong_word_messages(runner)
	_test_need_many(runner)
	_test_selection_kept(runner)
	_test_submit_ignored(runner)
	_test_story_earned(runner)
	_test_start_mystery(runner)
	_test_no_picture(runner)
	_test_right_picture(runner)
	_test_wrong_pictures(runner)
	_test_selects_phrases(runner)
	_test_level_math(runner)
	_test_movie_levels(runner)
	_test_picks(runner)
	_test_determinism(runner)
	_test_no_stories(runner)

func _sentence_words(sentence_index: int) -> Array:
	var words: Array = []
	for group in SIZES.size():
		for ii in SIZES[group]:
			words.append({"text": "zib%d%d%d" % [sentence_index, group, ii], "tail": "", "part": PARTS[group]})
	words.back().tail = "."
	return words

func _words(list_size: int) -> Rr3Words:
	var levels: Array = []
	for level in Rr3ClueHoundsRules.MAX_LEVEL + 1:
		var stories: Array = []
		for story in list_size:
			var sentences: Array = []
			for ii in Rr3ClueHoundsRules.SENTENCE_COUNT:
				sentences.append(_sentence_words(ii))
			stories.append({"text_id": level * 100 + story, "sentences": sentences, "question": "Quib?", "answer_name": "Vosk", "pictures": PICTURES})
		levels.append(stories)
	return Rr3Words.create({"clue_stories": levels})

func _rules(level: int, list_size: int = LONG_LIST, seed_value: int = SEED, history: Array[int] = []) -> Rr3ClueHoundsRules:
	var rng = RandomNumberGenerator.new()
	rng.seed = seed_value
	return Rr3ClueHoundsRules.create(level, _words(list_size), rng, history)

func _started(level: int) -> Rr3ClueHoundsRules:
	var rules = _rules(level)
	rules.new_story()
	rules.next_sentence()
	return rules

func _choose(rules: Rr3ClueHoundsRules, chosen: Array) -> void:
	rules.selected.fill(false)
	for word in chosen:
		rules.selected[word] = true

func _choose_target(rules: Rr3ClueHoundsRules) -> void:
	_choose(rules, rules.sentence.group_words(rules.target_group))

func _other_group(rules: Rr3ClueHoundsRules) -> int:
	return (rules.target_group + 1) % rules.sentence.group_count()

func _test_new_story(runner: Node) -> void:
	var rules = _rules(1)
	var seen = {}
	var always_reset = true
	for ii in DRAWS:
		rules.points = 6
		rules.sentence_index = 3
		always_reset = rules.new_story() and rules.points == 0 and rules.sentence_index == -1 and rules.text_id == 100 + rules.story_index and always_reset
		seen[rules.story_index] = true
	runner.assert_true(always_reset, "clue new story resets progress")
	runner.assert_true(seen.size() == LONG_LIST, "clue every story occurs")

func _test_story_avoidance(runner: Node) -> void:
	var rules = _rules(0)
	var drawn: Array[int] = []
	var repeated = false
	for ii in DRAWS:
		rules.new_story()
		repeated = repeated or drawn.slice(-Rr3ClueHoundsRules.STORY_HISTORY_SIZE).has(rules.story_index)
		drawn.append(rules.story_index)
	runner.assert_true(not repeated, "clue recent stories are not drawn again")
	var short_rules = _rules(0, SHORT_LIST)
	var immediate = false
	var previous = -1
	for ii in DRAWS:
		short_rules.new_story()
		immediate = immediate or short_rules.story_index == previous
		previous = short_rules.story_index
	runner.assert_true(immediate, "clue short list allows any story")

func _test_shared_history(runner: Node) -> void:
	var history: Array[int] = []
	var first = _rules(0, LONG_LIST, SEED, history)
	var drawn: Array[int] = []
	for ii in Rr3ClueHoundsRules.STORY_HISTORY_SIZE + 2:
		first.new_story()
		drawn.append(first.story_index)
	runner.assert_true(history == drawn.slice(-Rr3ClueHoundsRules.STORY_HISTORY_SIZE), "clue history holds the last seven")
	var second = _rules(3, LONG_LIST, SEED + 1, history)
	var recent = history.duplicate()
	second.new_story()
	runner.assert_true(not recent.has(second.story_index) and history.back() == second.story_index, "clue history is shared")

func _test_next_sentence(runner: Node) -> void:
	var rules = _rules(0)
	rules.new_story()
	for ii in Rr3ClueHoundsRules.SENTENCE_COUNT:
		var sentence = rules.next_sentence()
		runner.assert_true(sentence != null and rules.sentence_index == ii and sentence.words[0].text == "zib%d00" % ii, "clue sentences in order")
		runner.assert_true(rules.try_index == 0 and not rules.selected.has(true) and rules.selected.size() == sentence.words.size(), "clue sentence resets selection")
		runner.assert_true(rules.target_group >= 0 and rules.target_group < sentence.group_count(), "clue sentence has a target")
		rules.toggle(0)
		rules.submit()
	runner.assert_true(rules.next_sentence() == null and rules.next_sentence() == null, "clue no sixth sentence")

func _test_target_spread(runner: Node) -> void:
	var rules = _rules(0)
	var counts = [0, 0, 0]
	for ii in DRAWS:
		rules.new_story()
		rules.next_sentence()
		counts[rules.target_group] += 1
	runner.assert_true(counts.min() > DRAWS / 5, "clue target is uniform over groups")

func _test_groups(runner: Node) -> void:
	var sentence = Rr3ClueHoundsSentence.create(_sentence_words(0))
	runner.assert_true(sentence.group_count() == 3 and sentence.group_parts == PARTS, "clue groups by part")
	runner.assert_true(sentence.word_groups == [0, 1, 1, 1, 2, 2] and sentence.group_words(1) == [1, 2, 3], "clue group members")

func _test_phrase_text(runner: Node) -> void:
	var sentence = Rr3ClueHoundsSentence.create([
		{"text": "vosk,", "tail": "", "part": 0},
		{"text": "tand", "tail": "", "part": 1},
		{"text": "mib", "tail": "!", "part": 1},
		{"text": "plen,", "tail": "", "part": 2},
		{"text": "dax", "tail": "?", "part": 3},
		{"text": "wug", "tail": ".", "part": 4},
	])
	runner.assert_true(sentence.phrase_text(0) == "vosk" and sentence.phrase_text(2) == "plen", "clue phrase drops a comma")
	runner.assert_true(sentence.phrase_text(1) == "tand mib!" and sentence.phrase_text(3) == "dax?" and sentence.phrase_text(4) == "wug.", "clue phrase keeps endings")

func _test_toggle_phrase(runner: Node) -> void:
	var rules = _started(0)
	runner.assert_true(rules.toggle(2) and rules.selected == [false, true, true, true, false, false], "clue phrase toggle selects the group")
	rules.toggle(4)
	runner.assert_true(rules.selected == [false, false, false, false, true, true], "clue phrase toggle clears others")
	rules.toggle(5)
	runner.assert_true(not rules.selected.has(true), "clue phrase toggle twice clears")

func _test_toggle_word(runner: Node) -> void:
	var rules = _started(2)
	rules.toggle(2)
	rules.toggle(4)
	runner.assert_true(rules.selected == [false, false, true, false, true, false], "clue word toggle selects single words")
	rules.toggle(2)
	runner.assert_true(rules.selected == [false, false, false, false, true, false], "clue word toggle flips one")

func _test_toggle_rejected(runner: Node) -> void:
	var rules = _rules(0)
	runner.assert_true(not rules.toggle(0), "clue toggle without a sentence")
	rules.new_story()
	rules.next_sentence()
	runner.assert_true(not rules.toggle(-1) and not rules.toggle(rules.selected.size()), "clue toggle out of range")

func _test_submit_correct(runner: Node) -> void:
	for wrong_tries in Rr3ClueHoundsRules.TRY_LIMIT:
		var rules = _started(0)
		for ii in wrong_tries:
			_choose(rules, [])
			rules.submit()
		_choose_target(rules)
		runner.assert_true(rules.submit() == Rr3ClueHoundsRules.Outcome.CORRECT and rules.points == Rr3ClueHoundsRules.POINTS_BY_TRY[wrong_tries], "clue points by try")

func _wrong_group_try(runner: Node, rules: Rr3ClueHoundsRules, expected: Rr3ClueHoundsRules.Feedback, label: String) -> void:
	var group = _other_group(rules)
	_choose(rules, rules.sentence.group_words(group))
	var outcome = rules.submit()
	runner.assert_true(outcome == Rr3ClueHoundsRules.Outcome.WRONG and rules.last_feedback == expected and rules.feedback_part == PARTS[group], label)

func _test_wrong_first(runner: Node) -> void:
	_wrong_group_try(runner, _started(1), Rr3ClueHoundsRules.Feedback.WRONG_FIRST, "clue first wrong phrase")

func _test_wrong_second(runner: Node) -> void:
	var rules = _started(1)
	_choose(rules, [])
	rules.submit()
	_wrong_group_try(runner, rules, Rr3ClueHoundsRules.Feedback.WRONG_SECOND, "clue second wrong phrase")

func _test_reveal(runner: Node) -> void:
	for level in [0, 2]:
		var rules = _started(level)
		var expected = Rr3ClueHoundsRules.Feedback.REVEAL_PHRASE if level == 0 else Rr3ClueHoundsRules.Feedback.REVEAL_WORDS
		_choose(rules, rules.sentence.group_words(_other_group(rules)))
		rules.submit()
		rules.submit()
		runner.assert_true(rules.submit() == Rr3ClueHoundsRules.Outcome.REVEALED and rules.last_feedback == expected, "clue third try reveals")
		runner.assert_true(rules.feedback_part == PARTS[rules.target_group] and rules.points == 0, "clue reveal names the target and scores nothing")

func _test_nothing_chosen(runner: Node) -> void:
	for level in [0, 2]:
		var rules = _started(level)
		var expected = Rr3ClueHoundsRules.Feedback.NO_PHRASE if level == 0 else Rr3ClueHoundsRules.Feedback.NO_WORD
		for ii in Rr3ClueHoundsRules.TRY_LIMIT:
			runner.assert_true(rules.submit() == Rr3ClueHoundsRules.Outcome.WRONG and rules.last_feedback == expected and rules.try_index == ii + 1, "clue empty submit uses a try")
		runner.assert_true(rules.submit() == Rr3ClueHoundsRules.Outcome.IGNORED, "clue empty third try ends the sentence")

func _started_with_target(level: int, size: int) -> Rr3ClueHoundsRules:
	var rules = _started(level)
	rules.target_group = SIZES.find(size)
	return rules

func _test_wrong_word_messages(runner: Node) -> void:
	var cases = [
		[1, [1], Rr3ClueHoundsRules.Feedback.ONE_WORD_OTHER],
		[1, [0, 1, 2], Rr3ClueHoundsRules.Feedback.ONE_WORD_OTHERS],
		[3, [1, 4], Rr3ClueHoundsRules.Feedback.MANY_WORDS_OTHER],
		[3, [0, 4], Rr3ClueHoundsRules.Feedback.MANY_WORDS_OTHERS],
	]
	for case in cases:
		var rules = _started_with_target(2, case[0])
		_choose(rules, case[1])
		for ii in Rr3ClueHoundsRules.TRY_LIMIT - 1:
			runner.assert_true(rules.submit() == Rr3ClueHoundsRules.Outcome.WRONG and rules.last_feedback == case[2] and rules.needed_words == case[0], "clue wrong word message %d" % case[2])

func _test_need_many(runner: Node) -> void:
	var rules = _started_with_target(3, 3)
	_choose(rules, [1, 2])
	runner.assert_true(rules.submit() == Rr3ClueHoundsRules.Outcome.WRONG and rules.last_feedback == Rr3ClueHoundsRules.Feedback.NEED_MANY and rules.needed_words == 3, "clue missing words")
	rules.submit()
	runner.assert_true(rules.submit() == Rr3ClueHoundsRules.Outcome.REVEALED, "clue missing words reveal on try three")

func _test_selection_kept(runner: Node) -> void:
	var rules = _started_with_target(2, 3)
	_choose(rules, [0, 2])
	rules.submit()
	runner.assert_true(rules.selected == [true, false, true, false, false, false], "clue selection kept after wrong")

func _test_submit_ignored(runner: Node) -> void:
	var rules = _rules(0)
	runner.assert_true(rules.submit() == Rr3ClueHoundsRules.Outcome.IGNORED, "clue submit without a sentence")
	rules = _started(0)
	_choose_target(rules)
	rules.submit()
	runner.assert_true(rules.submit() == Rr3ClueHoundsRules.Outcome.IGNORED and rules.points == 2, "clue submit after correct")
	rules.next_sentence()
	_choose(rules, rules.sentence.group_words(_other_group(rules)))
	for ii in Rr3ClueHoundsRules.TRY_LIMIT:
		rules.submit()
	_choose_target(rules)
	runner.assert_true(rules.submit() == Rr3ClueHoundsRules.Outcome.IGNORED and rules.points == 2, "clue submit after reveal")

func _play_story(rules: Rr3ClueHoundsRules, missed: int) -> Array[bool]:
	var earned: Array[bool] = []
	rules.new_story()
	for ii in Rr3ClueHoundsRules.SENTENCE_COUNT:
		rules.next_sentence()
		if ii < missed:
			_choose(rules, [])
			rules.submit()
			rules.submit()
		_choose_target(rules)
		rules.submit()
		earned.append(rules.story_earned())
	rules.next_sentence()
	earned.append(rules.story_earned())
	return earned

func _test_story_earned(runner: Node) -> void:
	runner.assert_true(_play_story(_rules(0), 0) == [false, false, false, false, true, true], "clue story earned at ten points")
	runner.assert_true(not _play_story(_rules(0), 1).has(true), "clue nine points do not earn")

func _test_start_mystery(runner: Node) -> void:
	var rules = _rules(0)
	rules.new_story()
	var answer_positions = {}
	var orders = {}
	var always_complete = true
	var sorted_pictures = PICTURES.duplicate()
	sorted_pictures.sort()
	for ii in DRAWS:
		var order = rules.start_mystery()
		var sorted_order = order.duplicate()
		sorted_order.sort()
		always_complete = always_complete and Array(sorted_order) == sorted_pictures and order == rules.picture_order
		answer_positions[order.find(PICTURES[0])] = true
		orders[str(order)] = true
	runner.assert_true(always_complete, "clue mystery shuffles the pictures")
	runner.assert_true(answer_positions.size() == Rr3ClueHoundsRules.PICTURE_COUNT and orders.size() == 24, "clue every order occurs")

func _mystery() -> Rr3ClueHoundsRules:
	var rules = _rules(0)
	rules.new_story()
	rules.start_mystery()
	return rules

func _wrong_position(rules: Rr3ClueHoundsRules) -> int:
	return (rules.picture_order.find(PICTURES[0]) + 1) % Rr3ClueHoundsRules.PICTURE_COUNT

func _test_no_picture(runner: Node) -> void:
	var rules = _mystery()
	runner.assert_true(rules.choose_picture(-1) == Rr3ClueHoundsRules.MysteryOutcome.NO_PICTURE and rules.mystery_wrong == 0, "clue no picture uses no try")

func _test_right_picture(runner: Node) -> void:
	var rules = _mystery()
	runner.assert_true(rules.choose_picture(rules.picture_order.find(PICTURES[0])) == Rr3ClueHoundsRules.MysteryOutcome.CORRECT, "clue right picture")

func _test_wrong_pictures(runner: Node) -> void:
	var rules = _mystery()
	var wrong = _wrong_position(rules)
	runner.assert_true(rules.choose_picture(wrong) == Rr3ClueHoundsRules.MysteryOutcome.TRY_AGAIN, "clue first wrong picture")
	runner.assert_true(rules.choose_picture(wrong) == Rr3ClueHoundsRules.MysteryOutcome.ANSWERED, "clue second wrong picture")
	runner.assert_true(rules.choose_picture(wrong) == Rr3ClueHoundsRules.MysteryOutcome.IGNORED and rules.choose_picture(-1) == Rr3ClueHoundsRules.MysteryOutcome.IGNORED, "clue mystery closed")

func _test_selects_phrases(runner: Node) -> void:
	runner.assert_true(range(4).map(Rr3ClueHoundsRules.selects_phrases) == [true, true, false, false], "clue phrase levels")

func _test_level_math(runner: Node) -> void:
	runner.assert_true(range(4).map(Rr3ClueHoundsRules.next_level) == [1, 2, 3, 3], "clue next level")
	runner.assert_true(not Rr3ClueHoundsRules.deadline_due(6) and Rr3ClueHoundsRules.deadline_due(7) and Rr3ClueHoundsRules.deadline_due(8), "clue deadline from seven")

func _test_movie_levels(runner: Node) -> void:
	runner.assert_true(range(4).map(Rr3ClueHoundsRules.movie_levels) == [[1], [2], [3], [1, 2, 3, 3]], "clue movie levels")

func _test_picks(runner: Node) -> void:
	var low = _rules(1)
	var high = _rules(2)
	var captions = {}
	var praise = {}
	var rare = {}
	var high_rare = {}
	for ii in DRAWS:
		captions[low.pick_caption_variant()] = true
		praise[low.pick_praise()] = true
		var drawn = low.rare_praise()
		rare[drawn] = rare.get(drawn, 0) + 1
		high_rare[high.rare_praise()] = true
	runner.assert_true(captions.size() == 3 and captions.keys().all(func(value): return value >= 0 and value < 3), "clue caption variants")
	runner.assert_true(praise.size() == 4 and praise.keys().all(func(value): return value >= 0 and value < 4), "clue praise range")
	runner.assert_true(rare.size() == 3 and rare.keys().all(func(value): return value >= -1 and value < 2), "clue rare praise range")
	runner.assert_true(rare[-1] > DRAWS * 3 / 4 and high_rare.keys() == [-1], "clue rare praise is rare and low level only")

func _trace(seed_value: int) -> Array:
	var rules = _rules(0, LONG_LIST, seed_value)
	var trace: Array = []
	for ii in SHORT_LIST:
		rules.new_story()
		rules.next_sentence()
		trace.append([rules.story_index, rules.target_group, rules.start_mystery().duplicate()])
	return trace

func _test_determinism(runner: Node) -> void:
	runner.assert_true(_trace(SEED) == _trace(SEED), "clue same seed repeats")

func _test_no_stories(runner: Node) -> void:
	var rules = _rules(0, 0)
	runner.assert_true(not rules.new_story() and rules.next_sentence() == null, "clue no stories")
