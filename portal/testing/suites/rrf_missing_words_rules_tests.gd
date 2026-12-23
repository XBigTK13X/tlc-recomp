extends RefCounted

const Verdict = RrfMissingWordsRules.Verdict
const NOTHING = RrfMissingWordsRules.NOTHING

const SEED = 29
const STORY_COUNT = 8
const PAGE_COUNT = 4
const DEALS = 200
const CHOICE_COUNTS = [6, 7, 8]
const MAIN_FIRST = "main0"
const MAIN_SECOND = "main1"
const OTHER_FIRST = "other0"
const SENSE_WORD = "sense"
const GRAMMAR_WORD = "grammar"
const SILENT_WORD = "silent"

func run(runner: Node) -> void:
	_test_stories(runner)
	_test_pages(runner)
	_test_choices(runner)
	_test_pick_up(runner)
	_test_put_back(runner)
	_test_place(runner)
	_test_take(runner)
	_test_settle(runner)
	_test_verdict_clips(runner)
	_test_phrase_clips(runner)
	_test_finished_clips(runner)

func _choice(word: String, verdicts: Array, main_for: int = -1) -> Dictionary:
	var owl_clip = "" if word == SILENT_WORD else "owl_" + word
	return {"word": word, "verdicts": verdicts, "main_for": float(main_for), "clip": "say_" + word, "owl_clip": owl_clip}

func _choice_list(count: int) -> Array:
	var list: Array = [
		_choice(MAIN_FIRST, ["X", "C"], 0),
		_choice(OTHER_FIRST, ["X", "S"]),
		_choice(MAIN_SECOND, ["S", "X"], 1),
		_choice(SENSE_WORD, ["C", "S"]),
		_choice(GRAMMAR_WORD, ["S", "C"]),
		_choice(SILENT_WORD, ["C", "S"]),
	]
	for ii in count - list.size():
		list.append(_choice("extra" + str(ii), ["S", "S"]))
	return list

func _phrase(blank: int, name: String) -> Dictionary:
	var has_blank = blank != NOTHING
	return {
		"before": name, "after": "", "blank": float(blank), "clip": "clip_" + name,
		"other_clip": "other_" + name if has_blank else "",
		"before_clip": "before_" + name if has_blank else "",
		"after_clip": "after_" + name if has_blank else "",
	}

func _table() -> Dictionary:
	var stories: Array = []
	for story_index in STORY_COUNT:
		var story: Array = []
		for page_index in PAGE_COUNT:
			var levels: Array = []
			for count in CHOICE_COUNTS:
				var first = _phrase(0, "first")
				var second = _phrase(1, "second")
				first["before_clip"] = ""
				second["after_clip"] = ""
				levels.append({"phrases": [first, _phrase(NOTHING, str(story_index) + str(page_index)), second], "choices": _choice_list(count)})
			story.append(levels)
		stories.append(story)
	return {
		"stories": stories, "turn_to_player": "turn", "turn_back": "back", "praise": ["p0", "p1", "p2", "p3", "p4", "p5"],
		"wrong_opening": "opening", "wrong_sense": [["word", "sense_a"], ["sense_b", "word", "sense_c"]],
		"wrong_grammar": [["grammar_a", "word", "grammar_b"], ["word", "grammar_c"]],
		"story_finished": ["f1", "f2", "f3", "f4", "f5", "f6", "f7", "f8"], "gap_sound": "gap",
	}

func _rules(seed_value: int = SEED, level: int = 1) -> RrfMissingWordsRules:
	var random = RandomNumberGenerator.new()
	random.seed = seed_value
	var random_pick = RrfRandomPick.new()
	random_pick.random = random
	var rules = RrfMissingWordsRules.create(_table(), random_pick, random)
	rules.deal_story(level)
	return rules

func _find(rules: RrfMissingWordsRules, word: String) -> int:
	var choices = rules.choices()
	for ii in choices.size():
		if choices[ii]["word"] == word:
			return ii
	return NOTHING

func _put(rules: RrfMissingWordsRules, word: String, blank: int) -> Verdict:
	rules.pick_up(_find(rules, word))
	return rules.place(blank)

func _words(rules: RrfMissingWordsRules) -> Array:
	return rules.choices().map(func(choice): return choice["word"])

func _state(rules: RrfMissingWordsRules) -> Array:
	return [rules.carried(), rules.placed(0), rules.placed(1)]

func _test_stories(runner: Node) -> void:
	var rules = _rules()
	var dealt: Array = [rules.story()]
	for ii in DEALS:
		rules.deal_story(1)
		dealt.append(rules.story())
	var repeated = range(dealt.size() - 4).filter(func(start):
		var window = {}
		for story in dealt.slice(start, start + 5):
			window[story] = true
		return window.size() != 5)
	runner.assert_true(repeated.is_empty(), "five stories in a row are different")
	runner.assert_true(range(STORY_COUNT).all(func(story): return dealt.has(story)), "every story comes")

func _test_pages(runner: Node) -> void:
	var rules = _rules()
	var story = rules.story()
	for page_index in PAGE_COUNT:
		runner.assert_true(rules.page() == page_index and rules.picture_frame() == story * 4 + page_index, "page " + str(page_index) + " and its picture")
		runner.assert_true(rules.phrases()[1]["before"] == str(story) + str(page_index), "the phrases of page " + str(page_index))
		if page_index < PAGE_COUNT - 1:
			runner.assert_true(not rules.next_page(), "next page before the last")
	_put(rules, MAIN_FIRST, 0)
	rules.pick_up(_find(rules, SENSE_WORD))
	var order = _words(rules)
	var state = _state(rules)
	runner.assert_true(rules.next_page(), "true after the last page")
	runner.assert_true(rules.page() == PAGE_COUNT - 1 and rules.story() == story and _words(rules) == order and _state(rules) == state, "the end of a story changes nothing")
	rules.deal_story(1)
	runner.assert_true(rules.page() == 0 and _state(rules) == [NOTHING, NOTHING, NOTHING], "a new story starts clean")

func _test_choices(runner: Node) -> void:
	for level in [1, 2, 3]:
		var rules = _rules(SEED, level)
		var words = _words(rules)
		var expected = _choice_list(CHOICE_COUNTS[level - 1]).map(func(choice): return choice["word"])
		words.sort()
		expected.sort()
		runner.assert_true(words == expected, "level " + str(level) + " offers a permutation of its choices")
	var firsts = {}
	for seed_value in DEALS:
		firsts[_rules(seed_value).choices()[0]["word"]] = true
	runner.assert_true(firsts.size() == CHOICE_COUNTS[0], "every word comes first")

func _test_pick_up(runner: Node) -> void:
	var rules = _rules()
	runner.assert_true(rules.is_listed(0) and rules.pick_up(0) and rules.carried() == 0, "a listed word is picked up")
	runner.assert_true(not rules.is_listed(0), "a carried word is not listed")
	runner.assert_true(not rules.pick_up(0) and not rules.pick_up(1) and rules.carried() == 0, "only one word is carried")
	rules.place(0)
	runner.assert_true(not rules.pick_up(0) and rules.carried() == NOTHING, "a placed word is not listed")

func _test_put_back(runner: Node) -> void:
	var rules = _rules()
	var order = _words(rules)
	runner.assert_true(not rules.put_back(), "nothing to put back")
	rules.pick_up(2)
	runner.assert_true(rules.put_back() and rules.is_listed(2) and _words(rules) == order, "the word returns to its place")

func _test_place(runner: Node) -> void:
	var expected = {MAIN_FIRST: [Verdict.RIGHT, Verdict.WRONG_SENSE], GRAMMAR_WORD: [Verdict.WRONG_GRAMMAR, Verdict.WRONG_SENSE], MAIN_SECOND: [Verdict.WRONG_GRAMMAR, Verdict.RIGHT]}
	for word in expected:
		for blank in 2:
			var rules = _rules()
			var number = _find(rules, word)
			runner.assert_true(_put(rules, word, blank) == expected[word][blank] and _state(rules)[blank + 1] == number and rules.carried() == NOTHING, word + " in blank " + str(blank))
	var rules = _rules()
	runner.assert_true(rules.place(0) == Verdict.REFUSED and _state(rules) == [NOTHING, NOTHING, NOTHING], "empty hands are refused")
	_put(rules, MAIN_FIRST, 0)
	rules.pick_up(_find(rules, SENSE_WORD))
	var state = _state(rules)
	runner.assert_true(rules.place(0) == Verdict.REFUSED and _state(rules) == state, "a filled blank is refused")
	runner.assert_true(rules.verdict_clips(Verdict.REFUSED, rules.carried()).is_empty(), "a refusal is silent")

func _test_take(runner: Node) -> void:
	var rules = _rules()
	runner.assert_true(not rules.take(0), "an empty blank gives nothing")
	var number = _find(rules, MAIN_FIRST)
	_put(rules, MAIN_FIRST, 0)
	rules.pick_up(_find(rules, SENSE_WORD))
	runner.assert_true(not rules.take(0) and rules.placed(0) == number, "no take while carrying")
	rules.put_back()
	runner.assert_true(rules.take(0) and rules.carried() == number and rules.placed(0) == NOTHING, "the word is carried from the blank")

func _test_settle(runner: Node) -> void:
	var rules = _rules()
	_put(rules, OTHER_FIRST, 0)
	var right = rules.placed(0)
	_put(rules, SENSE_WORD, 1)
	var wrong = rules.placed(1)
	runner.assert_true(not rules.settle() and rules.placed(0) == right and rules.placed(1) == NOTHING and rules.is_listed(wrong), "only the wrong word returns")
	runner.assert_true(not rules.settle() and rules.placed(0) == right, "one right word is not enough")
	_put(rules, MAIN_SECOND, 1)
	runner.assert_true(rules.settle() and rules.placed(0) == right, "the other right word counts")

func _test_verdict_clips(runner: Node) -> void:
	var rules = _rules()
	var praises: Array = []
	for ii in 40:
		var clips = rules.verdict_clips(Verdict.RIGHT, 0)
		runner.assert_true(clips.size() == 1 and not praises.slice(maxi(0, praises.size() - 4)).has(clips[0]), "a praise unlike the last four")
		praises.append(clips[0])
	var variants = {
		Verdict.WRONG_SENSE: [["owl_sense", "sense_a"], ["sense_b", "owl_sense", "sense_c"]],
		Verdict.WRONG_GRAMMAR: [["grammar_a", "owl_sense", "grammar_b"], ["owl_sense", "grammar_c"]],
	}
	var word = _find(rules, SENSE_WORD)
	for verdict in variants:
		var heard: Array = []
		for ii in 4:
			var clips = rules.verdict_clips(verdict, word)
			runner.assert_true(Array(clips.slice(0, 3)) == ["turn", "opening", "back"], "the owl turns around the opening")
			heard.append(Array(clips.slice(3)))
		runner.assert_true(heard[0] != heard[1] and heard[0] == heard[2] and heard[1] == heard[3] and variants[verdict].has(heard[0]) and variants[verdict].has(heard[1]), "the two variants alternate " + str(heard))
		var silent = rules.verdict_clips(verdict, _find(rules, SILENT_WORD))
		runner.assert_true(not silent.has("") and silent.size() >= 4, "a word without a clip is left out")

func _test_phrase_clips(runner: Node) -> void:
	var rules = _rules()
	var plain = "clip_" + str(rules.story()) + "0"
	runner.assert_true(Array(rules.phrase_clips(1)) == [plain], "a phrase without a blank")
	runner.assert_true(Array(rules.phrase_clips(0)) == ["gap", "after_first"], "an empty blank without a clip before it")
	runner.assert_true(Array(rules.phrase_clips(2)) == ["before_second", "gap"], "an empty blank without a clip after it")
	_put(rules, MAIN_FIRST, 0)
	runner.assert_true(Array(rules.phrase_clips(0)) == ["clip_first"], "the main word")
	rules.take(0)
	rules.put_back()
	_put(rules, OTHER_FIRST, 0)
	runner.assert_true(Array(rules.phrase_clips(0)) == ["other_first"], "the other right word")

func _test_finished_clips(runner: Node) -> void:
	var rules = _rules()
	for pair in [[1, "f1"], [8, "f8"], [9, "f8"]]:
		runner.assert_true(Array(rules.finished_clips(pair[0])) == ["turn", pair[1], "back"], "the speech for " + str(pair[0]) + " rounds")
