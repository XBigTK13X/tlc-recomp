extends RefCounted

const FIRST_LETTERS = "qxz"
const MIDDLE_LETTERS = "yw"
const LAST_LETTERS = "jvk"
const SEED = 4848
const SEED_COUNT = 60
const SHARE_DRAWS = 1000
const ABSENT_LETTER = "Q"

static func mask_of(letters: String) -> String:
	var mask = ""
	for letter in SortRules.ALPHABET:
		mask += "1" if letters.contains(letter) else "0"
	return mask

static func synthetic_masks() -> Array:
	return [mask_of(FIRST_LETTERS), mask_of(MIDDLE_LETTERS), mask_of(LAST_LETTERS)]

static func synthetic_words() -> Array:
	var words: Array = []
	for first in FIRST_LETTERS:
		for middle in MIDDLE_LETTERS:
			for last in LAST_LETTERS:
				words.append(first + middle + last)
	return words

static func seeded(seed_value: int) -> RandomNumberGenerator:
	var rng = RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng

static func slot_letters(slot: int) -> String:
	return [FIRST_LETTERS, MIDDLE_LETTERS, LAST_LETTERS][slot]

static func round_at(level: int, chosen_letter: String, seed_value: int) -> SortRules:
	return SortRules.start_round(level, chosen_letter, synthetic_words(), synthetic_masks(), seeded(seed_value))

static func used_count(rules: SortRules) -> int:
	return rules.used.count(true)

static func crate_of_kind(rules: SortRules, matching: bool, rng: RandomNumberGenerator) -> bool:
	for attempt in 200:
		if rules.current_matches() == matching:
			return true
		rules.next_crate(rng)
	return false

func run(runner: Node) -> void:
	_test_fixed_levels(runner)
	_test_random_slot_level(runner)
	_test_chosen_letter(runner)
	_test_strip_letters(runner)
	_test_decisions(runner)
	_test_completion(runner)
	_test_mistakes_order(runner)
	_test_marks(runner)
	_test_match_share(runner)
	_test_determinism(runner)
	_test_choose_letter(runner)

func _test_fixed_levels(runner: Node) -> void:
	var expected_slots = [0, 2, 1]
	for level in range(1, 4):
		var slot = expected_slots[level - 1]
		var problems: Array = []
		for seed_offset in SEED_COUNT:
			var rules = round_at(level, "", SEED + seed_offset)
			if rules.pattern_slot != slot:
				problems.append("slot " + str(rules.pattern_slot))
			if not slot_letters(slot).contains(rules.pattern_letter) or rules.pattern_letter.is_empty():
				problems.append("letter " + rules.pattern_letter)
			var text = rules.pattern_text()
			if text.length() != 3 or text[slot] != rules.pattern_letter or text.count(SortRules.BLANK) != 2:
				problems.append("text " + text)
			if rules.current_word_index == SortRules.NO_WORD or used_count(rules) != 1:
				problems.append("first crate " + str(rules.current_word_index))
		runner.assert_true(problems.is_empty(), "sort level " + str(level) + " uses slot " + str(slot) + " with a letter from its mask and draws a first crate " + str(problems.slice(0, 3)))

func _test_random_slot_level(runner: Node) -> void:
	var slots_seen = {}
	var problems: Array = []
	for seed_offset in SEED_COUNT:
		var rules = round_at(SortRules.LEVEL_COUNT, ABSENT_LETTER, SEED + seed_offset)
		slots_seen[rules.pattern_slot] = true
		if not slot_letters(rules.pattern_slot).contains(rules.pattern_letter) or rules.pattern_letter == ABSENT_LETTER:
			problems.append(rules.pattern_text())
	runner.assert_true(problems.is_empty() and slots_seen.size() == 3, "sort level 4 picks every slot with that slot's mask letter and ignores a chosen letter " + str(slots_seen.keys()) + " " + str(problems.slice(0, 3)))

func _test_chosen_letter(runner: Node) -> void:
	var problems: Array = []
	for level in range(1, 4):
		var slot = SortRules.LEVEL_SLOT[level - 1]
		var letter = slot_letters(slot)[1]
		var rules = round_at(level, letter, SEED)
		if rules.pattern_letter != letter or rules.pattern_text()[slot] != letter:
			problems.append(str(level) + " " + rules.pattern_text())
	runner.assert_true(problems.is_empty(), "a chosen letter on sort levels 1..3 becomes the pattern letter " + str(problems))

func _test_strip_letters(runner: Node) -> void:
	var masks = synthetic_masks()
	var expected = ["qxz", "jkv", "wy"]
	var actual: Array = []
	for level in range(1, 4):
		actual.append("".join(SortRules.letters_for_strip(level, masks)))
	runner.assert_true(actual == expected and SortRules.letters_for_strip(4, masks).is_empty(), "sort strip letters follow the level masks in alphabet order and level 4 has none " + str(actual))

func _test_decisions(runner: Node) -> void:
	var rng = seeded(SEED)
	var rules = round_at(1, "q", SEED)
	var found = crate_of_kind(rules, true, rng)
	var word_index = rules.current_word_index
	var outcome = rules.decide(true, rng)
	runner.assert_true(found and outcome == SortRules.SortOutcome.CORRECT and rules.kept == [{"word_index": word_index, "matched": true}] and rules.correct_count == 1 and rules.mistake_count == 0, "sort keeping a matching crate is correct and shelves it")
	rules = round_at(1, "q", SEED)
	found = crate_of_kind(rules, false, rng)
	word_index = rules.current_word_index
	outcome = rules.decide(true, rng)
	runner.assert_true(found and outcome == SortRules.SortOutcome.MISTAKE and rules.kept == [{"word_index": word_index, "matched": false}] and rules.mistake_count == 1 and rules.correct_count == 0, "sort keeping a non-matching crate is a mistake and still shelves it")
	rules = round_at(1, "q", SEED)
	found = crate_of_kind(rules, true, rng)
	word_index = rules.current_word_index
	outcome = rules.decide(false, rng)
	runner.assert_true(found and outcome == SortRules.SortOutcome.MISTAKE and rules.trash_mistakes == [word_index] and rules.kept.is_empty() and rules.mistake_count == 1, "sort trashing a matching crate is a mistake recorded in the trash tray")
	rules = round_at(1, "q", SEED)
	found = crate_of_kind(rules, false, rng)
	outcome = rules.decide(false, rng)
	runner.assert_true(found and outcome == SortRules.SortOutcome.DISCARDED and rules.kept.is_empty() and rules.trash_mistakes.is_empty() and rules.correct_count == 0 and rules.mistake_count == 0 and rules.current_word_index != SortRules.NO_WORD, "sort trashing a non-matching crate is discarded with no score and draws the next crate")

func _test_completion(runner: Node) -> void:
	var rng = seeded(SEED)
	var rules = round_at(2, "", SEED)
	var counted = 0
	var discarded = 0
	var complete_early = false
	for step in 200:
		if rules.is_round_complete():
			break
		var outcome = rules.decide(rules.current_matches(), rng)
		if outcome == SortRules.SortOutcome.DISCARDED:
			discarded += 1
		else:
			counted += 1
		if counted < SortRules.ROUND_LENGTH and rules.is_round_complete():
			complete_early = true
	runner.assert_true(rules.is_round_complete() and not complete_early and counted == 5 and discarded > 0 and rules.is_perfect() and rules.current_word_index == SortRules.NO_WORD, "sort round completes at exactly 5 counted decisions, discards do not count, 5 correct is perfect, no crate after completion (discarded " + str(discarded) + ")")
	var before = [rules.kept.duplicate(), rules.correct_count, rules.mistake_count]
	var late = rules.decide(true, rng)
	runner.assert_true(late == SortRules.SortOutcome.DISCARDED and before == [rules.kept, rules.correct_count, rules.mistake_count], "sort decide after completion changes nothing")
	rules = round_at(2, "", SEED + 1)
	crate_of_kind(rules, true, rng)
	rules.decide(false, rng)
	while not rules.is_round_complete():
		rules.decide(rules.current_matches(), rng)
	runner.assert_true(rules.is_round_complete() and not rules.is_perfect() and rules.correct_count == 4 and rules.mistake_count == 1, "sort round with one mistake completes but is not perfect")

func _test_mistakes_order(runner: Node) -> void:
	var rng = seeded(SEED + 2)
	var rules = round_at(3, "y", SEED + 2)
	crate_of_kind(rules, false, rng)
	var kept_wrong = rules.current_word_index
	rules.decide(true, rng)
	crate_of_kind(rules, true, rng)
	var trashed_first = rules.current_word_index
	rules.decide(false, rng)
	crate_of_kind(rules, true, rng)
	var trashed_second = rules.current_word_index
	rules.decide(false, rng)
	runner.assert_true(rules.mistakes() == [trashed_first, trashed_second, kept_wrong], "sort mistakes list trashed matches then kept non-matches in decision order " + str(rules.mistakes()))

func _test_marks(runner: Node) -> void:
	var rng = seeded(SEED + 3)
	var rules = round_at(1, "q", SEED + 3)
	rules.kept.append({"word_index": 0, "matched": true})
	var seen = {rules.current_word_index: true}
	var problems: Array = []
	var clears = 0
	for draw in 120:
		var available = rules.unused_indices(true).size() > 0 and rules.unused_indices(false).size() > 0
		var drawn = rules.next_crate(rng)
		if available:
			if seen.has(drawn):
				problems.append("repeat " + str(drawn) + " at draw " + str(draw))
			seen[drawn] = true
		else:
			clears += 1
			if used_count(rules) != 1:
				problems.append("marks not cleared at draw " + str(draw))
			seen = {drawn: true}
	runner.assert_true(problems.is_empty() and clears > 0, "sort crates never repeat in a visit until a kind runs out, which clears the marks (" + str(clears) + " clears) " + str(problems.slice(0, 3)))
	var visit_used: Array = []
	var first = SortRules.start_round(1, "q", synthetic_words(), synthetic_masks(), seeded(SEED), visit_used)
	var second = SortRules.start_round(1, "q", synthetic_words(), synthetic_masks(), seeded(SEED + 9), visit_used)
	runner.assert_true(visit_used.size() == synthetic_words().size() and first.used == second.used and used_count(second) >= 1, "sort used marks persist across rounds of one visit")
	rules = round_at(1, "q", SEED)
	rules.clear_marks()
	var matching = rules.unused_indices(true)
	for ii in matching.size() - 4:
		rules.used[matching[ii]] = true
	rules.used[rules.unused_indices(false)[0]] = true
	rules.next_crate(rng)
	runner.assert_true(used_count(rules) == 1, "sort marks clear at a round's first draw when at most 4 matching words remain")

func _test_match_share(runner: Node) -> void:
	var rng = seeded(SEED + 4)
	var rules = round_at(1, "x", SEED + 4)
	var matched = 0
	for draw in SHARE_DRAWS:
		rules.next_crate(rng)
		if rules.current_matches():
			matched += 1
	var percent = matched * 100 / SHARE_DRAWS
	runner.assert_true(percent >= 50 and percent <= 70, "sort crates match about 60 percent of the time (" + str(percent) + ")")

func _test_determinism(runner: Node) -> void:
	var sequences: Array = []
	for repeat in 2:
		var rng = seeded(SEED + 5)
		var rules = SortRules.start_round(4, "", synthetic_words(), synthetic_masks(), rng)
		var sequence: Array = [rules.pattern_text(), rules.current_word_index]
		for step in 12:
			if rules.is_round_complete():
				break
			rules.decide(step % 2 == 0, rng)
			sequence.append(rules.current_word_index)
		sequences.append(sequence)
	runner.assert_true(sequences[0] == sequences[1] and sequences[0].size() > 3, "sort same seed gives the same pattern and crate sequence")

func _test_choose_letter(runner: Node) -> void:
	var matched = 0
	var problems: Array = []
	for seed_offset in 200:
		var rng = seeded(SEED + seed_offset)
		var rules = SortRules.start_round(2, "", synthetic_words(), synthetic_masks(), rng)
		var letter = "k" if rules.pattern_letter != "k" else "j"
		rules.choose_letter(letter, rng)
		if rules.pattern_letter != letter or rules.pattern_text() != "__" + letter:
			problems.append(rules.pattern_text())
		if used_count(rules) != 2:
			problems.append("used " + str(used_count(rules)))
		if rules.current_matches():
			matched += 1
	var percent = matched * 100 / 200
	runner.assert_true(problems.is_empty() and percent >= 45 and percent <= 75, "sort choose_letter replaces the letter, keeps the first draw marked, and draws a crate at the match ratio (" + str(percent) + ") " + str(problems.slice(0, 3)))
