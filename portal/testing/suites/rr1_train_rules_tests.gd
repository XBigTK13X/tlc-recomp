extends RefCounted

const LETTERS = "bqxz"
const DEAD_END_WORDS = ["bbb", "bbz", "xbb", "xqb", "xqz"]
const STARVED_WORDS = ["bqx", "zqx", "xqx", "qqx"]
const UNCHAINED_WORDS = ["bqx", "zzb", "xbq"]
const SEED = 5050
const TRAINS_PER_LEVEL = 200
const SLOT_SEEDS = 300
const KEPT_POOL_MASK = {3: TrainRules.KEEP_FIRST, 5: TrainRules.KEEP_MIDDLE, 6: TrainRules.KEEP_LAST}

static func full_words() -> Array:
	var words: Array = []
	for first in LETTERS:
		for middle in LETTERS:
			for last in LETTERS:
				words.append(first + middle + last)
	return words

static func seeded(seed_value: int) -> RandomNumberGenerator:
	var rng = RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng

static func chain_words(rules: TrainRules) -> Array:
	var result: Array = []
	for word_index in rules.chain:
		result.append(rules.words[word_index])
	return result

static func pool_exclusions_hold(current: String, word: String) -> bool:
	match TrainRules.same_mask(current, word):
		TrainRules.KEEP_FIRST:
			return word[1] != current[2] and word[2] != current[1]
		TrainRules.KEEP_MIDDLE:
			return word[0] != current[2] and word[2] != current[0]
		TrainRules.KEEP_LAST:
			return word[0] != current[1] and word[1] != current[0]
	return false

func run(runner: Node) -> void:
	_test_same_mask(runner)
	_test_valid_next(runner)
	_test_chains(runner)
	_test_dead_end(runner)
	_test_visit_marks(runner)
	_test_choices(runner)
	_test_empty_pool(runner)
	_test_winner_slots(runner)
	_test_picks(runner)
	_test_determinism(runner)
	_test_tutorial_stage(runner)

func _test_same_mask(runner: Node) -> void:
	runner.assert_true(TrainRules.same_mask("bqx", "bqx") == 7, "identical words have same-mask 7")
	runner.assert_true(TrainRules.same_mask("bqx", "bzq") == 4, "first letter only gives 4")
	runner.assert_true(TrainRules.same_mask("bqx", "zqb") == 2, "middle letter only gives 2")
	runner.assert_true(TrainRules.same_mask("bqx", "zbx") == 1, "last letter only gives 1")
	runner.assert_true(TrainRules.same_mask("bqx", "zxb") == 0, "disjoint words give 0")
	runner.assert_true(Array(TrainRules.shared_letters("bqx", "zqx")) == [false, true, true], "shared letters flag kept positions")

func _test_valid_next(runner: Node) -> void:
	var pairs = {3: "zqx", 5: "bzx", 6: "bqz", 4: "bzz", 7: "bqx"}
	var expected = [[], [3], [6], [3, 5], [3, 5, 6]]
	for level in range(1, 5):
		var accepted: Array = []
		for mask in [3, 4, 5, 6, 7]:
			if TrainRules.is_valid_next("bqx", pairs[mask], level):
				accepted.append(mask)
		runner.assert_true(accepted == expected[level], "level " + str(level) + " accepts masks " + str(expected[level]) + ", got " + str(accepted))

func _test_chains(runner: Node) -> void:
	for level in range(1, 5):
		var rules = TrainRules.create(level, full_words())
		var rng = seeded(SEED + level)
		var problems: Array = []
		for ii in TRAINS_PER_LEVEL:
			rules.start_train(rng)
			var words = chain_words(rules)
			if words.size() != TrainRules.CAR_COUNT:
				problems.append(words)
				continue
			var distinct = {}
			for word in words:
				distinct[word] = true
			if distinct.size() != TrainRules.CAR_COUNT:
				problems.append(words)
			for link in range(1, TrainRules.CAR_COUNT):
				if not TrainRules.is_valid_next(words[link - 1], words[link], level):
					problems.append(words)
		runner.assert_true(problems.is_empty(), "level " + str(level) + " chains have 4 distinct words with valid links " + str(problems.slice(0, 3)))

func _test_dead_end(runner: Node) -> void:
	var rules = TrainRules.create(4, DEAD_END_WORDS)
	var rng = seeded(SEED)
	var problems: Array = []
	for ii in 60:
		var engine = rules.start_train(rng)
		var words = chain_words(rules)
		if engine == "" or words.size() != TrainRules.CAR_COUNT:
			problems.append(words)
			continue
		for link in range(1, TrainRules.CAR_COUNT):
			if not TrainRules.is_valid_next(words[link - 1], words[link], 4):
				problems.append(words)
	runner.assert_true(problems.is_empty(), "a list with dead-end branches still yields full chains " + str(problems.slice(0, 3)))
	var unchained = TrainRules.create(4, UNCHAINED_WORDS)
	runner.assert_true(unchained.start_train(seeded(SEED)) == "" and unchained.choices == null, "a list with no full chain gives no train instead of looping")

func _test_visit_marks(runner: Node) -> void:
	var words = full_words()
	var rules = TrainRules.create(4, words)
	var rng = seeded(SEED)
	var engines = {}
	var problems: Array = []
	for ii in words.size():
		rules.start_train(rng)
		var engine_index = rules.engine_word_index()
		if engines.has(engine_index):
			problems.append(words[engine_index])
		engines[engine_index] = true
	runner.assert_true(problems.is_empty() and engines.size() == words.size() and rules.visit_mark_count == words.size(), "engine words do not repeat until every word has been an engine word " + str(problems.slice(0, 3)))
	rules.start_train(rng)
	runner.assert_true(rules.visit_mark_count == 1, "marks clear when every word is marked")
	rules.start_train(rng)
	rules.set_level(2, rng)
	runner.assert_true(rules.visit_mark_count == 1 and rules.level == 2, "set_level clears the marks and starts a train")

func _test_choices(runner: Node) -> void:
	for level in range(1, 5):
		var rules = TrainRules.create(level, full_words())
		var rng = seeded(SEED * 3 + level)
		var problems: Array = []
		for ii in 100:
			rules.start_train(rng)
			while rules.choices != null:
				var choices = rules.choices
				var current = rules.current_word()
				var winner = rules.words[rules.chain[rules.step]]
				if choices.words.count(winner) != 1 or choices.words[choices.winner_index] != winner:
					problems.append(["winner", current, choices.words])
				var distractor_masks: Array = []
				for slot in 3:
					if slot == choices.winner_index:
						continue
					var word = choices.words[slot]
					var mask = TrainRules.same_mask(current, word)
					distractor_masks.append(mask)
					if not [4, 2, 1].has(mask) or not pool_exclusions_hold(current, word):
						problems.append(["pool", current, word])
					for check_level in range(1, 5):
						if TrainRules.is_valid_next(current, word, check_level):
							problems.append(["valid", current, word])
				if distractor_masks[0] == distractor_masks[1] or not distractor_masks.has(KEPT_POOL_MASK[choices.mask]):
					problems.append(["kept", current, choices.words, choices.mask])
				if choices.mask != TrainRules.same_mask(current, winner):
					problems.append(["mask", current, winner])
				rules.pick(choices.winner_index, rng)
		runner.assert_true(problems.is_empty(), "level " + str(level) + " choices hold the winner once and two distractors from different pools, kept pool by mask, exclusions honored " + str(problems.slice(0, 3)))

func _test_empty_pool(runner: Node) -> void:
	var rules = TrainRules.create(1, STARVED_WORDS)
	var engine = rules.start_train(seeded(SEED))
	runner.assert_true(engine != "" and rules.chain.size() == TrainRules.CAR_COUNT and rules.choices == null and rules.next_choices(seeded(SEED)) == null, "an empty distractor pool gives null choices")
	runner.assert_true(rules.pick(0, seeded(SEED)) == null, "picking without choices does nothing")

func _test_winner_slots(runner: Node) -> void:
	var counts = [0, 0, 0]
	for ii in SLOT_SEEDS:
		var rules = TrainRules.create(4, full_words())
		rules.start_train(seeded(SEED + ii))
		counts[rules.choices.winner_index] += 1
	runner.assert_true(counts[0] > 0 and counts[1] > 0 and counts[2] > 0, "winner slots spread over all three slots " + str(counts))

func _test_picks(runner: Node) -> void:
	var rng = seeded(SEED + 11)
	var rules = TrainRules.create(3, full_words())
	rules.start_train(rng)
	var count_before = rules.train_count
	var first_choices = rules.choices
	var wrong_slot = (first_choices.winner_index + 1) % 3
	var wrong = rules.pick(wrong_slot, rng)
	runner.assert_true(not wrong.correct and wrong.hint and not wrong.failed and wrong.wrong_streak == 1 and rules.choices == first_choices and rules.step == 1 and wrong.word_index == first_choices.word_indices[wrong_slot], "a first wrong pick sets hint and keeps the choices")
	var winner = rules.winner_word()
	var correct = rules.pick(first_choices.winner_index, rng)
	runner.assert_true(correct.correct and correct.wrong_streak == 0 and rules.step == 2 and rules.cars[1] == winner and rules.choices != first_choices and rules.current_word() == winner and not correct.complete, "a correct pick loads the car, advances, resets the streak, and deals new choices")
	var again = rules.pick((rules.choices.winner_index + 1) % 3, rng)
	runner.assert_true(again.hint and not again.failed, "wrong, correct, wrong gives a hint again, not a failure")
	var failed = rules.pick((rules.choices.winner_index + 2) % 3, rng)
	runner.assert_true(failed.failed and not failed.hint and failed.wrong_streak == 2, "a second wrong pick in a row fails the train")
	rules.start_train(rng)
	runner.assert_true(rules.step == 1 and rules.wrong_streak == 0 and rules.train_count == count_before + 1 and rules.cars[1] == "", "a new train after a failure starts at step 1 with no streak")
	var last: TrainRules.TrainPickResult = null
	for ii in 3:
		last = rules.pick(rules.choices.winner_index, rng)
	runner.assert_true(last.complete and rules.is_train_complete() and rules.choices == null and chain_words(rules) == Array(rules.cars), "three correct picks complete the train with the chain loaded")
	runner.assert_true(rules.pick(0, rng) == null, "a complete train takes no more picks")
	rules.start_train(rng)
	runner.assert_true(rules.step == 1 and rules.wrong_streak == 0 and rules.train_count == count_before + 2 and not rules.is_train_complete(), "a new train after completion starts at step 1")

func _test_determinism(runner: Node) -> void:
	var signatures: Array = []
	for attempt in 2:
		var rules = TrainRules.create(4, full_words())
		var rng = seeded(SEED + 99)
		var signature: Array = []
		for ii in 5:
			rules.start_train(rng)
			signature.append(chain_words(rules))
			signature.append(rules.choices.words.duplicate())
			signature.append(rules.choices.winner_index)
		signatures.append(signature)
	runner.assert_true(signatures[0] == signatures[1], "the same seed gives the same chains and choices")

func _test_tutorial_stage(runner: Node) -> void:
	var rules = TrainRules.create(1, full_words())
	rules.load_stage({"choices": ["zqx", "bqq", "xzb"], "cars": ["bqx", "   ", "   ", "   "]}, 1, 0)
	runner.assert_true(rules.current_word() == "bqx" and rules.winner_word() == "zqx" and rules.choices.mask == 3 and rules.cars[1] == "", "a tutorial stage loads its words, step, and winner slot")
