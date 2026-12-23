extends RefCounted

const WORD_COUNT = 11
const NEVER_DEALT = 9
const EASY_WORDS = [0, 4, 5, 10]
const DEALS = 400
const SEED = 5
const ALPHABET = "abcdefghijk"

func run(runner: Node) -> void:
	_test_classes(runner)
	_test_rows(runner)
	_test_letters(runner)
	_test_texts(runner)
	_test_answers(runner)
	_test_clips(runner)

func _table(word_text: String = "", right: String = "") -> Dictionary:
	var words: Array = []
	for word_index in WORD_COUNT:
		var questions: Array = []
		for row in 2:
			var text = word_text if word_text != "" else "w" + ALPHABET[word_index] + ("first" if row == 0 else "later")
			var letter = right if right != "" else ("w" if row == 0 else "a")
			if word_text == "" and row == 1:
				text = "w" + ALPHABET[word_index] + "xza"
				letter = "z"
			questions.append({"word": text, "right": letter, "wrong": ["q", "v"], "wrong_clips": [str(word_index) + str(row) + "q", str(word_index) + str(row) + "v"]})
		words.append({"class": 1 if word_index in EASY_WORDS else 2, "word_clip": "word" + str(word_index), "praise_clip": "praise" + str(word_index), "questions": questions})
	return {
		"words": words, "never_dealt": NEVER_DEALT, "solved_for_class_two": 2,
		"answer_wrong": {"opening": "open", "first_letter": ["first_a", "first_b"], "later_letter": ["later_a", "later_b"]},
		"answer_right": ["right_a", "right_b"],
	}

func _rules(table: Dictionary, seed_value: int = SEED) -> RrfPictureSpellingRules:
	var random = RandomNumberGenerator.new()
	random.seed = seed_value
	var random_pick = RrfRandomPick.new()
	random_pick.random = random
	return RrfPictureSpellingRules.create(table, random_pick, random)

func _test_classes(runner: Node) -> void:
	runner.assert_true([0, 1, 2, 3].map(func(solved): return RrfPictureSpellingRules.word_class(solved, 2)) == [1, 1, 2, 2], "two solved words move to class 2")
	for solved in [0, 2]:
		var rules = _rules(_table())
		var seen = {}
		for ii in DEALS:
			rules.deal(solved)
			seen[rules.word_number()] = true
		var allowed = range(WORD_COUNT).filter(func(index): return (index in EASY_WORDS) == (solved < 2) and index != NEVER_DEALT)
		var dealt = seen.keys()
		dealt.sort()
		runner.assert_true(dealt == allowed, "solved " + str(solved) + " deals every allowed word and no other " + str(dealt))

func _test_rows(runner: Node) -> void:
	var rules = _rules(_table())
	var gaps: Array = []
	for ii in 40:
		rules.deal(0 if ii % 3 == 0 else 2)
		gaps.append(rules.gap())
	runner.assert_true(range(1, gaps.size()).all(func(index): return (gaps[index] == 0) != (gaps[index - 1] == 0)), "the two rows alternate whatever the word")

func _test_letters(runner: Node) -> void:
	var orders = {}
	for seed_value in 100:
		var rules = _rules(_table(), seed_value)
		rules.deal(0)
		var sorted_letters = rules.letters().duplicate()
		sorted_letters.sort()
		var expected = ["q", "v", "w" if rules.gap() == 0 else "z"]
		expected.sort()
		runner.assert_true(sorted_letters == expected, "the letters are the row's three")
		orders["".join(rules.letters().map(func(letter): return "r" if letter in ["w", "z"] else letter))] = true
	runner.assert_true(orders.size() == 6, "all six orders appear")

func _test_texts(runner: Node) -> void:
	var twice = _rules(_table("banana", "a"))
	twice.deal(0)
	runner.assert_true(twice.gap() == 1 and twice.question_text() == "b_nana", "the gap is the first place of the right letter")
	for case in [["cat", "c", "_at", "qat"], ["cat", "t", "ca_", "caq"]]:
		var rules = _rules(_table(case[0], case[1]))
		rules.deal(0)
		var plate = rules.letters().find("q")
		runner.assert_true(rules.question_text() == case[2] and rules.text_with(plate) == case[3] and rules.word() == case[0], case[2] + " texts")

func _test_answers(runner: Node) -> void:
	var rules = _rules(_table("cat", "c"))
	rules.deal(0)
	var right = rules.letters().find("c")
	var wrong = rules.letters().find("q")
	runner.assert_true(rules.answer(wrong) == RrfPictureSpellingRules.Verdict.WRONG and rules.is_used(wrong), "a wrong letter is used up")
	runner.assert_true(rules.answer(wrong) == RrfPictureSpellingRules.Verdict.USED and not rules.is_used(right), "a used letter changes nothing")
	runner.assert_true(rules.answer(right) == RrfPictureSpellingRules.Verdict.RIGHT and rules.answer(right) == RrfPictureSpellingRules.Verdict.USED, "the right letter is right once")
	rules.deal(0)
	runner.assert_true(range(3).all(func(plate): return not rules.is_used(plate)), "a new deal clears the used plates")

func _test_clips(runner: Node) -> void:
	for case in [["c", "first_a", "first_b"], ["t", "later_a", "later_b"]]:
		var rules = _rules(_table("cat", case[0]))
		rules.deal(0)
		var number = str(rules.word_number())
		var plate = rules.letters().find("v")
		var clips = rules.answer_clips(plate)
		var row = clips[1].substr(number.length(), 1)
		runner.assert_true(clips == ["open", number + row + "v", case[1], "word" + number, case[2]], "a wrong answer has five clips " + str(clips))
		runner.assert_true(rules.answer_clips(rules.letters().find(case[0])) == ["praise" + number, "right_a", "word" + number, "right_b"], "the right answer has four")
