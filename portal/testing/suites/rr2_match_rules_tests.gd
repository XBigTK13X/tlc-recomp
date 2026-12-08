extends RefCounted

const SEED = 3131
const DEALS = 400
const STRIDES = [2, 2, 4, 3]
const FIRST_STARTS = [0, 200, 400, 700]
const SOUND_BASES = [50000, 60000, 70000, 80000]
const STEP_COUNT = 5
const WINDOWS_PER_STEP = 8
const WORD_SLOTS = 900
const EXPECTED_STEPS = [0, 0, 0, 1, 1, 1, 2, 2, 2, 3, 3, 3, 4, 4, 4]

static func nonsense_word(word_index: int) -> String:
	return "zq" + char(97 + word_index / 676) + char(97 + word_index / 26 % 26) + char(97 + word_index % 26)

static func is_blank(level: int, word_index: int) -> bool:
	var stride: int = STRIDES[level]
	if stride == 2:
		return false
	var offset = word_index - FIRST_STARTS[level]
	var window = offset / stride
	return window % 2 == 0 and offset % stride == window / 2 % stride

static func synthetic_tables() -> Dictionary:
	var words: Array = []
	words.resize(WORD_SLOTS)
	words.fill("")
	var levels: Array = []
	for level in STRIDES.size():
		var steps: Array = []
		for step in STEP_COUNT:
			steps.append({"start": FIRST_STARTS[level] + step * WINDOWS_PER_STEP * STRIDES[level], "count": WINDOWS_PER_STEP})
		for ii in STEP_COUNT * WINDOWS_PER_STEP * STRIDES[level]:
			var word_index = FIRST_STARTS[level] + ii
			if not is_blank(level, word_index):
				words[word_index] = nonsense_word(word_index)
		levels.append({"stride": STRIDES[level], "sound_base": SOUND_BASES[level], "steps": steps})
	return {"match_words": words, "match_levels": levels}

func run(runner: Node) -> void:
	_test_deal_shape(runner)
	_test_step_index(runner)
	_test_windows(runner)
	_test_adjacent_pairs(runner)
	_test_window_pairs(runner)
	_test_sound_ids(runner)
	_test_card_order(runner)
	_test_pick(runner)
	_test_pair_by_number(runner)
	_test_resolve(runner)
	_test_cleared(runner)
	_test_cursor(runner)
	_test_hints(runner)
	_test_clear_board(runner)
	_test_item_reset(runner)
	_test_level_up(runner)
	_test_touch(runner)
	_test_sheet_rows(runner)
	_test_determinism(runner)
	_test_starved_source(runner)

func _rules(level: int, seed_value: int = SEED, tables: Dictionary = {}) -> Rr2MatchRules:
	var rng = RandomNumberGenerator.new()
	rng.seed = seed_value
	var word_tables = tables if not tables.is_empty() else synthetic_tables()
	return Rr2MatchRules.create(level, Rr2Words.create(word_tables), rng)

func _dealt(level: int, shuffled: bool = true) -> Rr2MatchRules:
	var rules = _rules(level)
	rules.deal(shuffled)
	return rules

func _word_index(level: int, card: Rr2MatchCard) -> int:
	return card.sound_id - SOUND_BASES[level] + FIRST_STARTS[level]

func _window(level: int, card: Rr2MatchCard) -> int:
	return (_word_index(level, card) - FIRST_STARTS[level]) / STRIDES[level]

func _signature(rules: Rr2MatchRules) -> Array:
	return rules.cards.map(func(card): return [card.word, card.sound_id, card.pair, card.sheet_row])

func _test_deal_shape(runner: Node) -> void:
	for level in STRIDES.size():
		var rules = _dealt(level)
		rules.pick(0)
		rules.pick(1)
		rules.set_cursor(7)
		rules.deal()
		var pairs = rules.cards.map(func(card): return card.pair)
		pairs.sort()
		var free = rules.cards.all(func(card): return not card.claimed)
		runner.assert_true(rules.cards.size() == 12 and pairs == [0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5] and free, "match L%d deals 12 free cards in 6 pairs" % level)
		runner.assert_true(rules.first_card == -1 and rules.second_card == -1 and rules.cursor == 0, "match L%d deal resets picks and cursor" % level)

func _test_step_index(runner: Node) -> void:
	var rules = _rules(0)
	var steps: Array = []
	for gems in Rr2MatchRules.GEMS_PER_LEVEL:
		for items in range(0, Rr2MatchRules.ITEMS_PER_GEM, Rr2MatchRules.ITEMS_PER_BOARD):
			rules.load_progress(0, 0, items, gems, false)
			steps.append(rules.step_index())
	runner.assert_true(steps == EXPECTED_STEPS, "match step index over the 15 boards")

func _test_windows(runner: Node) -> void:
	for level in STRIDES.size():
		var rules = _rules(level)
		var correct = true
		for gems in Rr2MatchRules.GEMS_PER_LEVEL:
			rules.load_progress(0, 0, 4, gems, false)
			var step = rules.step_index()
			var seen = {}
			for ii in DEALS / 4:
				rules.deal()
				var windows = {}
				for card in rules.cards:
					windows[_window(level, card)] = true
					seen[_window(level, card)] = true
				correct = correct and windows.size() == Rr2MatchRules.PAIR_COUNT
				correct = correct and windows.keys().all(func(window): return window / WINDOWS_PER_STEP == step)
			correct = correct and seen.size() == WINDOWS_PER_STEP
		runner.assert_true(correct, "match L%d draws 6 different windows of the step" % level)

func _test_adjacent_pairs(runner: Node) -> void:
	for level in [0, 1]:
		var rules = _rules(level)
		var correct = true
		for ii in DEALS:
			rules.deal(false)
			for pair_number in Rr2MatchRules.PAIR_COUNT:
				var first = _word_index(level, rules.cards[pair_number * 2])
				var second = _word_index(level, rules.cards[pair_number * 2 + 1])
				correct = correct and (first - FIRST_STARTS[level]) % 2 == 0 and second == first + 1
				correct = correct and rules.cards[pair_number * 2].word == nonsense_word(first) and rules.cards[pair_number * 2 + 1].word == nonsense_word(second)
		runner.assert_true(correct, "match L%d pairs a window's two words" % level)

func _test_window_pairs(runner: Node) -> void:
	for level in [2, 3]:
		var rules = _rules(level)
		var correct = true
		var offsets = {}
		for ii in DEALS:
			rules.deal(false)
			for pair_number in Rr2MatchRules.PAIR_COUNT:
				var first = rules.cards[pair_number * 2]
				var second = rules.cards[pair_number * 2 + 1]
				correct = correct and _window(level, first) == _window(level, second) and first.sound_id != second.sound_id
				for card in [first, second]:
					correct = correct and not card.word.is_empty() and card.word == nonsense_word(_word_index(level, card))
					offsets[(_word_index(level, card) - FIRST_STARTS[level]) % STRIDES[level]] = true
		runner.assert_true(correct, "match L%d pairs two different filled words of one window" % level)
		runner.assert_true(offsets.size() == STRIDES[level], "match L%d uses every filled offset" % level)

func _test_sound_ids(runner: Node) -> void:
	var words = Rr2Words.create(synthetic_tables())
	for level in STRIDES.size():
		var rules = _dealt(level)
		var correct = rules.cards.all(func(card):
			var word_index = _word_index(level, card)
			return card.word == words.match_word(word_index) and card.sound_id == words.match_sound_id(level, word_index))
		runner.assert_true(correct, "match L%d cards carry their word clip id" % level)

func _test_card_order(runner: Node) -> void:
	var rules = _rules(0)
	var ordered = true
	for ii in DEALS:
		rules.deal(false)
		for slot in Rr2MatchRules.CARD_COUNT:
			ordered = ordered and rules.cards[slot].pair == slot / 2
	runner.assert_true(ordered, "match unshuffled deal keeps slot order")
	var apart = false
	for ii in DEALS:
		rules.deal()
		for index in Rr2MatchRules.CARD_COUNT:
			var partner = rules.partner_card(index)
			var column_gap = absi(partner % 4 - index % 4)
			var row_gap = absi(partner / 4 - index / 4)
			apart = apart or column_gap + row_gap > 1
	runner.assert_true(apart, "match shuffled deal separates pairs")

func _test_pick(runner: Node) -> void:
	var rules = _dealt(0)
	runner.assert_true(rules.can_pick(3) and rules.pick(3) and rules.first_card == 3 and rules.second_card == -1 and rules.cards[3].claimed, "match first pick claims a card")
	runner.assert_true(not rules.can_pick(3) and not rules.pick(3) and rules.second_card == -1, "match refuses a claimed card")
	runner.assert_true(rules.pick(5) and rules.second_card == 5 and rules.cards[5].claimed and rules.has_two_up(), "match second pick claims a card")
	runner.assert_true(not rules.pick(6) and not rules.cards[6].claimed and rules.first_card == 3 and rules.second_card == 5, "match refuses a third card")
	runner.assert_true(not rules.pick(-1) and not rules.pick(Rr2MatchRules.CARD_COUNT), "match refuses a card off the board")

func _test_pair_by_number(runner: Node) -> void:
	var rules = _dealt(0, false)
	for card in rules.cards:
		card.word = nonsense_word(0)
	rules.pick(0)
	rules.pick(2)
	runner.assert_true(not rules.is_pair() and rules.resolve() == Rr2MatchRules.Outcome.MISS, "match same text across pairs does not match")
	rules.pick(0)
	rules.pick(1)
	runner.assert_true(rules.is_pair(), "match same pair number matches")

func _test_resolve(runner: Node) -> void:
	var rules = _dealt(0, false)
	runner.assert_true(rules.resolve() == Rr2MatchRules.Outcome.NONE, "match resolve with no card does nothing")
	rules.pick(0)
	runner.assert_true(rules.resolve() == Rr2MatchRules.Outcome.NONE and rules.first_card == 0 and rules.cards[0].claimed and not rules.is_pair(), "match resolve with one card changes nothing")
	rules.pick(1)
	var matched = rules.resolve()
	runner.assert_true(matched == Rr2MatchRules.Outcome.PAIR and rules.cards[0].claimed and rules.cards[1].claimed and rules.first_card == -1 and rules.second_card == -1, "match pair stays claimed")
	rules.pick(2)
	rules.pick(4)
	var missed = rules.resolve()
	runner.assert_true(missed == Rr2MatchRules.Outcome.MISS and not rules.cards[2].claimed and not rules.cards[4].claimed and rules.first_card == -1 and rules.second_card == -1, "match miss releases both cards")

func _test_cleared(runner: Node) -> void:
	var rules = _dealt(0, false)
	for index in Rr2MatchRules.CARD_COUNT - 1:
		rules.pick(index)
		if rules.has_two_up():
			rules.resolve()
	runner.assert_true(not rules.all_claimed() and not rules.is_cleared(), "match is not all claimed after 11 picks")
	rules.pick(Rr2MatchRules.CARD_COUNT - 1)
	runner.assert_true(rules.all_claimed() and not rules.is_cleared(), "match 12th pick claims all but does not clear")
	rules.resolve()
	runner.assert_true(rules.all_claimed() and rules.is_cleared(), "match resolving the last pair clears the board")

func _test_cursor(runner: Node) -> void:
	var rules = _dealt(0)
	runner.assert_true(not rules.move_cursor(-1, 0) and not rules.move_cursor(0, -1) and rules.cursor == 0, "match cursor stops at the top left")
	runner.assert_true(rules.move_cursor(1, 0) and rules.cursor == 1 and rules.move_cursor(0, 1) and rules.cursor == 5, "match cursor moves one cell")
	rules.set_cursor(11)
	runner.assert_true(not rules.move_cursor(1, 0) and not rules.move_cursor(0, 1) and rules.cursor == 11, "match cursor stops at the bottom right")
	rules.set_cursor(3)
	runner.assert_true(not rules.move_cursor(1, 0) and rules.cursor == 3, "match cursor does not wrap to the next row")

func _test_hints(runner: Node) -> void:
	var rules = _dealt(0, false)
	runner.assert_true(rules.hint_card() == 0 and rules.partner_card(0) == 1, "match hints the lowest free card")
	rules.pick(0)
	rules.pick(1)
	rules.resolve()
	runner.assert_true(rules.hint_card() == 2 and rules.partner_card(0) == -1, "match hint skips found pairs")
	rules.pick(7)
	runner.assert_true(rules.hint_card() == 7 and rules.partner_card(7) == 6, "match hints the card that is up")
	for index in range(2, Rr2MatchRules.CARD_COUNT):
		rules.cards[index].claimed = true
	rules.first_card = -1
	runner.assert_true(rules.hint_card() == -1 and rules.partner_card(-1) == -1, "match has no hint on a full board")

func _test_clear_board(runner: Node) -> void:
	var rules = _rules(0)
	rules.load_progress(3, 4, 0, 1, false)
	var reached: Array = []
	for ii in 5:
		reached.append(rules.clear_board())
	runner.assert_true(reached == [false, false, false, false, true], "match tenth item reports a gem")
	runner.assert_true(rules.correct_count == 8 and rules.item_count == 10 and rules.gem_count == 2 and rules.try_count == 4, "match cleared boards add correct, items, and a gem")

func _test_item_reset(runner: Node) -> void:
	var rules = _rules(1)
	rules.load_progress(5, 2, 10, 2, false)
	var changed = rules.prepare_board()
	runner.assert_true(not changed and rules.level == 1 and rules.item_count == 0 and rules.gem_count == 2 and not rules.level_complete, "match full item row resets without a level change")
	rules.load_progress(5, 2, 4, 2, false)
	runner.assert_true(not rules.prepare_board() and rules.item_count == 4, "match partial item row is kept")

func _test_level_up(runner: Node) -> void:
	var rules = _rules(1)
	rules.load_progress(15, 2, 10, 3, false)
	var changed = rules.prepare_board()
	runner.assert_true(changed and rules.level == 2 and rules.item_count == 0 and rules.gem_count == 0 and rules.level_complete, "match three gems move up a level")
	runner.assert_true(rules.correct_count == 15 and rules.try_count == 2, "match level up keeps correct and tries")
	var top = _rules(Rr2MatchRules.MAX_LEVEL)
	top.load_progress(15, 0, 10, 3, false)
	changed = top.prepare_board()
	runner.assert_true(not changed and top.level == Rr2MatchRules.MAX_LEVEL and top.item_count == 0 and top.gem_count == 0 and top.level_complete, "match top level stays and resets")

func _test_touch(runner: Node) -> void:
	var rules = _rules(0)
	rules.load_progress(6, 3, 2, 1, false)
	rules.touch()
	runner.assert_true(rules.correct_count == 6 and rules.try_count == 3, "match touch keeps scores on an open level")
	rules.load_progress(6, 3, 2, 1, true)
	rules.touch()
	runner.assert_true(rules.correct_count == 0 and rules.try_count == 0 and not rules.level_complete and rules.item_count == 2 and rules.gem_count == 1, "match touch clears scores of a completed level")

func _test_sheet_rows(runner: Node) -> void:
	var rules = _rules(0)
	var rows = {}
	for ii in 20:
		rules.deal()
		for card in rules.cards:
			rows[card.sheet_row] = true
	runner.assert_true(rows.size() == 2 and rows.has(0) and rows.has(1), "match cards use both mole sheet rows")

func _test_determinism(runner: Node) -> void:
	for level in STRIDES.size():
		var first = _rules(level)
		var second = _rules(level)
		var same = true
		for ii in 20:
			first.deal()
			second.deal()
			same = same and _signature(first) == _signature(second)
		runner.assert_true(same, "match L%d repeats deals for a seed" % level)

func _test_starved_source(runner: Node) -> void:
	var rules = _rules(0, SEED, {"match_words": []})
	rules.deal()
	runner.assert_true(rules.cards.is_empty() and not rules.all_claimed() and not rules.is_cleared() and rules.hint_card() == -1, "match deals nothing from an empty word source")
