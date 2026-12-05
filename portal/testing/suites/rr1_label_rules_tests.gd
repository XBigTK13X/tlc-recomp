extends RefCounted

const SYNTHETIC_WORDS = ["bxq", "cjz", "dvk", "fyw", "gzx", "hqv"]
const VOWEL_WORDS = ["zaq", "xiv", "jox"]
const SEED = 5151
const OTHER_SEED = 909
const EXPECTED_CAN_COUNTS = [5, 5, 5, 11]
const EXPECTED_BLANKS = [[0], [2], [1], [0, 1, 2]]

static func group_of(words: Array) -> Array:
	var group: Array = []
	for ii in words.size():
		group.append({"word": words[ii], "picture_id": 90000 + ii, "base_sound_effect_id": 91000 + ii * 4, "sound_effect_count": 2})
	return group

static func seeded(seed_value: int) -> RandomNumberGenerator:
	var rng = RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng

static func letter_counts(letters: Array) -> Dictionary:
	var counts = {}
	for letter in letters:
		counts[letter] = counts.get(letter, 0) + 1
	return counts

func run(runner: Node) -> void:
	_test_can_counts_and_blanks(runner)
	_test_distractors(runner)
	_test_solvable(runner)
	_test_determinism(runner)
	_test_placement(runner)
	_test_hints(runner)
	_test_fixed_round(runner)

func _test_can_counts_and_blanks(runner: Node) -> void:
	for level in range(1, LabelRules.LEVEL_COUNT + 1):
		var problems: Array = []
		for seed_offset in 10:
			var rules = LabelRules.deal(level, group_of(SYNTHETIC_WORDS), seeded(SEED + seed_offset))
			if rules.can_count() != EXPECTED_CAN_COUNTS[level - 1]:
				problems.append("cans " + str(rules.can_count()))
			if rules.records.size() != LabelRules.WORD_COUNT or letter_counts(rules.words()).size() != LabelRules.WORD_COUNT:
				problems.append("words " + str(rules.words()))
			if rules.paint_color < 0 or rules.paint_color >= LabelRules.PAINT_COLOR_COUNT:
				problems.append("color " + str(rules.paint_color))
			if rules.can_letters.has(LabelRules.EMPTY_CAN):
				problems.append("empty can " + str(rules.can_letters))
			for word_index in LabelRules.WORD_COUNT:
				for letter_index in LabelRules.LETTER_COUNT:
					var expected_blank = EXPECTED_BLANKS[level - 1].has(letter_index)
					if rules.is_blank(word_index, letter_index) != expected_blank:
						problems.append("blank " + str(word_index) + "," + str(letter_index))
					var expected_text = LabelRules.BLANK_TEXT if expected_blank else rules.answer(word_index, letter_index)
					if rules.slot_text(word_index, letter_index) != expected_text:
						problems.append("text " + str(word_index) + "," + str(letter_index))
		runner.assert_true(problems.is_empty(), "level " + str(level) + " deals 3 words, " + str(EXPECTED_CAN_COUNTS[level - 1]) + " full cans, and blanks at " + str(EXPECTED_BLANKS[level - 1]) + " " + str(problems.slice(0, 3)))

func _test_distractors(runner: Node) -> void:
	for level in range(1, LabelRules.LEVEL_COUNT + 1):
		var problems: Array = []
		var seen = {}
		for seed_offset in 40:
			var rules = LabelRules.deal(level, group_of(SYNTHETIC_WORDS), seeded(SEED + seed_offset))
			var used = "".join(rules.words())
			if rules.distractors.size() != LabelRules.DISTRACTOR_COUNT or rules.distractors[0] == rules.distractors[1]:
				problems.append("count " + str(rules.distractors))
			for letter in rules.distractors:
				seen[letter] = true
				if used.contains(letter):
					problems.append(letter + " is in " + used)
				if not LabelRules.distractor_pool_for(level).contains(letter):
					problems.append(letter + " is outside the level pool")
		runner.assert_true(problems.is_empty() and seen.size() > 2, "level " + str(level) + " picks 2 different distractors from its pool that are in none of the words " + str(problems.slice(0, 3)))
	runner.assert_true(not LabelRules.ANY_DISTRACTORS.contains("k") and not LabelRules.ANY_DISTRACTORS.contains("q") and LabelRules.ANY_DISTRACTORS.length() == 21, "k and q are never distractors")
	for seed_offset in 20:
		var rules = LabelRules.deal(3, group_of(VOWEL_WORDS), seeded(OTHER_SEED + seed_offset))
		var sorted = rules.distractors.duplicate()
		sorted.sort()
		if sorted != ["e", "u"]:
			runner.assert_true(false, "level 3 distractors are the two vowels no word uses, got " + str(sorted))
			return
	runner.assert_true(true, "level 3 distractors are the two vowels no word uses")
	var starved = LabelRules.pick_distractors(3, ["abe", "iou"], seeded(SEED))
	runner.assert_true(starved.is_empty(), "an exhausted pool yields no distractors instead of looping")

func _test_solvable(runner: Node) -> void:
	for level in range(1, LabelRules.LEVEL_COUNT + 1):
		var problems: Array = []
		for seed_offset in 20:
			var rules = LabelRules.deal(level, group_of(SYNTHETIC_WORDS), seeded(SEED + seed_offset))
			var answers: Array = rules.open_slots().map(func(slot): return rules.answer(slot.x, slot.y))
			var answer_cans: Array = rules.can_letters.filter(func(letter): return not rules.distractors.has(letter))
			if letter_counts(answers) != letter_counts(answer_cans) or answer_cans.size() + rules.distractors.size() != rules.can_count():
				problems.append("cans " + str(rules.can_letters) + " answers " + str(answers))
				continue
			for slot in rules.open_slots():
				var can_index = rules.hint_can_for_slot(slot.x, slot.y)
				if can_index == LabelRules.NONE or rules.place(can_index, slot.x, slot.y) != LabelRules.PlacementResult.CORRECT:
					problems.append("slot " + str(slot))
					break
			if not rules.is_round_complete():
				problems.append("not complete")
			elif rules.can_letters.filter(func(letter): return letter != LabelRules.EMPTY_CAN).size() != rules.distractors.size():
				problems.append("left over " + str(rules.can_letters))
		runner.assert_true(problems.is_empty(), "level " + str(level) + " blanks are solved by exactly the answer cans, leaving the 2 distractors " + str(problems.slice(0, 3)))

func _test_determinism(runner: Node) -> void:
	for level in range(1, LabelRules.LEVEL_COUNT + 1):
		var first = _signature(LabelRules.deal(level, group_of(SYNTHETIC_WORDS), seeded(SEED)))
		var again = _signature(LabelRules.deal(level, group_of(SYNTHETIC_WORDS), seeded(SEED)))
		runner.assert_true(first == again, "level " + str(level) + " deals the same round for the same seed")
	var rounds = {}
	for seed_offset in 8:
		rounds[str(_signature(LabelRules.deal(4, group_of(SYNTHETIC_WORDS), seeded(OTHER_SEED + seed_offset))))] = true
	runner.assert_true(rounds.size() > 1, "different seeds deal different rounds")

func _signature(rules: LabelRules) -> Array:
	return [rules.words(), rules.can_letters, rules.paint_color]

func _test_placement(runner: Node) -> void:
	var rules = LabelRules.deal(1, group_of(SYNTHETIC_WORDS), seeded(SEED))
	var right_can = rules.hint_can_for_slot(0, 0)
	var wrong_can = rules.can_letters.find(rules.distractors[0])
	var wrong_letter = rules.can_letter(wrong_can)
	runner.assert_true(rules.place(wrong_can, 0, 0) == LabelRules.PlacementResult.WRONG and rules.can_letter(wrong_can) == wrong_letter and rules.is_open_slot(0, 0), "a wrong letter leaves the slot open and the can full")
	runner.assert_true(rules.place(right_can, 0, 1) == LabelRules.PlacementResult.SLOT_FILLED, "a letter that is not blank counts as filled")
	runner.assert_true(rules.place(right_can, 0, 0) == LabelRules.PlacementResult.CORRECT and rules.can_letter(right_can) == LabelRules.EMPTY_CAN and rules.slot_text(0, 0) == rules.answer(0, 0) and rules.is_word_complete(0), "a correct letter fills the slot, empties the can, and completes a level 1 word")
	runner.assert_true(rules.place(right_can, 0, 0) == LabelRules.PlacementResult.SLOT_FILLED, "a painted slot reports filled")
	runner.assert_true(rules.place(right_can, 1, 0) == LabelRules.PlacementResult.WRONG, "an empty can never fills a slot")
	runner.assert_true(not rules.is_round_complete() and not rules.is_word_complete(1), "the round is not complete with open slots")

func _test_hints(runner: Node) -> void:
	var rules = LabelRules.deal(4, group_of(SYNTHETIC_WORDS), seeded(SEED))
	runner.assert_true(rules.first_open_slot() == Vector2i(0, 0), "the first open slot is word 0 letter 0")
	var letter = rules.answer(1, 2)
	var target = rules.first_open_slot_for(letter)
	runner.assert_true(target.x >= 0 and rules.answer(target.x, target.y) == letter and rules.first_open_slot_for("#") == Vector2i(LabelRules.NONE, LabelRules.NONE), "first_open_slot_for finds the first open slot needing a letter")
	var can_index = rules.hint_can_for_slot(1, 2)
	var last_match = rules.can_letters.rfind(letter)
	runner.assert_true(can_index == last_match, "the help can is the last can holding the answer")

func _test_fixed_round(runner: Node) -> void:
	var records = group_of(SYNTHETIC_WORDS).slice(0, 3)
	var rules = LabelRules.fixed(1, records, 1, ["a", "b", "c", "d", "e"])
	runner.assert_true(rules.paint_color == 1 and rules.can_letters == ["a", "b", "c", "d", "e"] and rules.slot_text(1, 0) == LabelRules.BLANK_TEXT and rules.slot_text(1, 1) == "j", "a fixed round keeps its records, color, and can letters")
