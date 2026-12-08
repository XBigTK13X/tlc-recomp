extends RefCounted

const SyntheticWords = preload("res://testing/suites/rr2_word_mine_synthetic_words.gd")
const SEED = 6060
const ROUNDS = 400
const EXPECTED_MOVES = [
	["", "1425", "", "345"],
	["03", "25", "", "435"],
	["1403", "", "", "543"],
	["", "4152", "012", ""],
	["30", "52", "102", ""],
	["4130", "", "210", ""],
]

var _words: Rr2Words

func run(runner: Node) -> void:
	_words = Rr2Words.create(SyntheticWords.synthetic_tables())
	_test_compound_answer(runner)
	_test_compound_blank_side(runner)
	_test_compound_wrong_pairing(runner)
	_test_compound_rejected_strings(runner)
	_test_compound_blocked_words(runner)
	_test_compound_tile_spread(runner)
	_test_compound_unused_pair(runner)
	_test_family_answers(runner)
	_test_family_wrong_groups(runner)
	_test_family_wrong_records(runner)
	_test_family_wrong_fragments(runner)
	_test_family_blank_side(runner)
	_test_target_pool(runner)
	_test_typing_round(runner)
	_test_type_letter(runner)
	_test_erase_letter(runner)
	_test_typing_selection(runner)
	_test_submit_empty(runner)
	_test_submit_legal(runner)
	_test_submit_unknown(runner)
	_test_submit_repeated(runner)
	_test_pick_correct(runner)
	_test_pick_wrong(runner)
	_test_pick_ignored(runner)
	_test_completed_scores(runner)
	_test_move_table(runner)
	_test_move_without_selection(runner)
	_test_restore_selection(runner)
	_test_correct_tile_left(runner)
	_test_reward_due(runner)
	_test_add_item(runner)
	_test_convert_items(runner)
	_test_next_level(runner)
	_test_demo_rounds(runner)
	_test_determinism(runner)
	_test_starved_source(runner)

func _rules(level: int, seed_value: int = SEED) -> Rr2WordMineRules:
	var rng = RandomNumberGenerator.new()
	rng.seed = seed_value
	return Rr2WordMineRules.create(level, _words, rng)

func _started(level: int) -> Rr2WordMineRules:
	var rules = _rules(level)
	rules.new_round()
	return rules

func _rounds(level: int) -> Array:
	var rules = _rules(level)
	var rounds: Array = []
	for ii in ROUNDS:
		rounds.append(rules.new_round())
	return rounds

func _tiles_where(word_round: Rr2WordMineRound, is_correct: bool) -> Array:
	return word_round.tiles.filter(func(tile): return tile.correct == is_correct)

func _wrong_tiles(level: int) -> Array:
	var result: Array = []
	for word_round in _rounds(level):
		result.append_array(_tiles_where(word_round, false))
	return result

func _index_of(word_round: Rr2WordMineRound, is_correct: bool) -> int:
	for ii in word_round.tiles.size():
		if word_round.tiles[ii].present and word_round.tiles[ii].correct == is_correct:
			return ii
	return -1

func _type(rules: Rr2WordMineRules, text: String) -> void:
	for letter in text:
		rules.type_letter(letter)

func _snapshot(rules: Rr2WordMineRules) -> Array:
	var present: Array = rules.current.tiles.map(func(tile): return tile.present)
	return [rules.correct_count, rules.try_count, rules.level_complete, rules.selected_tile, rules.answered_tiles.duplicate(), present]

func _describe(word_round: Rr2WordMineRound) -> Array:
	return [word_round.target_index, word_round.shown, word_round.blank_first, word_round.tiles.map(func(tile): return [tile.text, tile.correct])]

func _test_compound_answer(runner: Node) -> void:
	var holds = _rounds(0).all(func(word_round):
		var correct = _tiles_where(word_round, true)
		var pair: Array = _words.compound_pairs()[word_round.target_index]
		var other = pair[0] if word_round.blank_first else pair[1]
		return correct.size() == 1 and correct[0].text == other and correct[0].source_record / 2 == word_round.target_index)
	runner.assert_true(holds, "compound rounds have one correct tile holding the other half")

func _test_compound_blank_side(runner: Node) -> void:
	var rounds = _rounds(0)
	var matches = rounds.all(func(word_round): return word_round.shown == _words.compound_pairs()[word_round.target_index][1 if word_round.blank_first else 0])
	var sides = rounds.map(func(word_round): return word_round.blank_first)
	runner.assert_true(matches and sides.has(true) and sides.has(false), "blank_first marks a given second half and both sides occur")

func _test_compound_wrong_pairing(runner: Node) -> void:
	var shared_rounds = 0
	var holds = true
	for word_round in _rounds(0):
		if word_round.shown == "qzz":
			shared_rounds += 1
		for tile in _tiles_where(word_round, false):
			var partner = _words.compound_pairs()[tile.source_record / 2][1 - tile.source_record % 2]
			holds = holds and tile.text != word_round.shown and partner != word_round.shown
	runner.assert_true(holds and shared_rounds > 0, "wrong words never equal or pair with the shown word")

func _test_compound_rejected_strings(runner: Node) -> void:
	var holds = _wrong_tiles(0).all(func(tile): return not [42, 43, 53].has(tile.source_record))
	runner.assert_true(holds, "wrong words never come from the three rejected strings")

func _test_compound_blocked_words(runner: Node) -> void:
	var holds = _wrong_tiles(0).all(func(tile): return not _words.blocked_words().has(tile.text))
	runner.assert_true(holds, "wrong words are never blocked words")

func _test_compound_tile_spread(runner: Node) -> void:
	var positions: Dictionary = {}
	var distinct = true
	for word_round in _rounds(0):
		var texts: Dictionary = {}
		for tile in word_round.tiles:
			texts[tile.text] = true
		distinct = distinct and texts.size() == 6
		positions[_index_of(word_round, true)] = true
	runner.assert_true(distinct and positions.size() == 6, "six distinct words and the answer reaches every tile")

func _test_compound_unused_pair(runner: Node) -> void:
	runner.assert_true(_rounds(0).all(func(word_round): return word_round.target_index != 21), "pair 21 is never the target")

func _test_family_answers(runner: Node) -> void:
	for level in [1, 2]:
		var holds = _rounds(level).all(func(word_round):
			var records = _words.family_words(level, word_round.target_index)
			var correct = _tiles_where(word_round, true)
			var positions: Dictionary = {}
			for tile in correct:
				if tile.source_group == word_round.target_index and tile.source_record % 2 == 1 and records[tile.source_record].word == tile.text:
					positions[tile.source_record] = true
			return word_round.shown == records[0].word and correct.size() == 3 and positions.size() == 3)
		runner.assert_true(holds, "level " + str(level) + " has the group label and three distinct parts")

func _test_family_wrong_groups(runner: Node) -> void:
	for level in [1, 2]:
		var holds = _rounds(level).all(func(word_round):
			var texts: Dictionary = {}
			for tile in word_round.tiles:
				texts[tile.text] = true
			return texts.size() == 6 and _tiles_where(word_round, false).all(func(tile): return tile.source_group != word_round.target_index and _words.family_words(level, tile.source_group)[tile.source_record].word == tile.text))
		runner.assert_true(holds, "level " + str(level) + " wrong parts are distinct parts of other groups")

func _test_family_wrong_records(runner: Node) -> void:
	for level in [1, 2]:
		var holds = _rounds(level).all(func(word_round):
			var own: Array = _words.family_words(level, word_round.target_index).map(func(record): return record.word)
			return _tiles_where(word_round, false).all(func(tile): return not own.has(tile.text)))
		runner.assert_true(holds, "level " + str(level) + " wrong parts equal no record of the target group")

func _test_family_wrong_fragments(runner: Node) -> void:
	for level in [1, 2]:
		var holds = _rounds(level).all(func(word_round):
			var fragments = _words.family_fragments(level, word_round.target_index)
			return _tiles_where(word_round, false).all(func(tile): return not fragments.has(tile.text)))
		runner.assert_true(holds, "level " + str(level) + " wrong parts are not blocked fragments")

func _test_family_blank_side(runner: Node) -> void:
	runner.assert_true(not _started(1).current.blank_first and _started(2).current.blank_first, "level 1 blanks the end and level 2 the start")

func _test_target_pool(runner: Node) -> void:
	var sizes = [SyntheticWords.PAIR_COUNT - 1, SyntheticWords.GROUP_COUNT, SyntheticWords.GROUP_COUNT, SyntheticWords.PATTERN_COUNT]
	for level in 4:
		var rules = _rules(level)
		var holds = true
		for pass_index in 3:
			var targets: Dictionary = {}
			for ii in sizes[level]:
				targets[rules.new_round().target_index] = true
			holds = holds and targets.size() == sizes[level]
		runner.assert_true(holds, "level " + str(level) + " targets do not repeat within a pass")

func _test_typing_round(runner: Node) -> void:
	var holds = _rounds(3).all(func(word_round):
		var carts = word_round.tiles.size() == 3 and word_round.tiles.all(func(cart): return cart.present and cart.text == "")
		var limit = 5 if word_round.target_index < 15 else 3
		return carts and word_round.shown == _words.patterns()[word_round.target_index].word and word_round.max_letters == limit)
	runner.assert_true(holds, "typing rounds have three empty carts, the pattern, and its letter limit")

func _test_type_letter(runner: Node) -> void:
	var rules = _started(3)
	var accepted = rules.type_letter("B") and rules.type_letter("z")
	var refused = not rules.type_letter("1") and not rules.type_letter(" ") and not rules.type_letter("") and not rules.type_letter("ab") and not rules.type_letter("{")
	_type(rules, "aaaaaaaa")
	var limited = rules.typed.length() == rules.current.max_letters and not rules.type_letter("a")
	runner.assert_true(accepted and refused and limited and rules.typed.begins_with("bz"), "typing folds case and refuses other characters and extra letters")
	var others = [0, 1, 2].all(func(level): return not _started(level).type_letter("a"))
	runner.assert_true(others, "levels 0 to 2 refuse typing")

func _test_erase_letter(runner: Node) -> void:
	var rules = _started(3)
	_type(rules, "ba")
	var erased = rules.erase_letter() and rules.typed == "b" and rules.erase_letter()
	runner.assert_true(erased and not rules.erase_letter() and rules.typed == "", "erasing removes the last letter until empty")

func _test_typing_selection(runner: Node) -> void:
	var rules = _started(3)
	_type(rules, "ba")
	var below = rules.selected_tile == -1
	rules.type_letter("b")
	var at_three = rules.selected_tile == 0
	rules.erase_letter()
	var erased = rules.selected_tile == -1
	rules.type_letter("b")
	rules.submit()
	_type(rules, "cec")
	runner.assert_true(below and at_three and erased and rules.selected_tile == 1, "three letters select the first present cart")

func _test_submit_empty(runner: Node) -> void:
	var rules = _started(3)
	_type(rules, "bab")
	rules.submit()
	var previous = rules.current
	var outcome = rules.submit()
	runner.assert_true(outcome == Rr2WordMineRules.Outcome.SKIPPED and rules.current != previous and rules.current.target_index != previous.target_index, "an empty submit starts a new round")
	runner.assert_true(rules.answered_tiles.is_empty() and rules.try_count == 1, "skipping empties the answers and counts no try")

func _test_submit_legal(runner: Node) -> void:
	var rules = _started(3)
	_type(rules, "bab")
	var outcome = rules.submit()
	var cart = rules.current.tiles[0]
	runner.assert_true(outcome == Rr2WordMineRules.Outcome.CORRECT and not cart.present and cart.text == "bab", "a legal ending fills the first cart")
	runner.assert_true(rules.answered_tiles == [0] and rules.correct_count == 1 and rules.try_count == 1 and rules.typed == "" and rules.selected_tile == -1, "a legal ending is counted")

func _test_submit_unknown(runner: Node) -> void:
	var rules = _started(3)
	_type(rules, "zzz")
	var outcome = rules.submit()
	var carts_kept = rules.current.tiles.all(func(cart): return cart.present)
	runner.assert_true(outcome == Rr2WordMineRules.Outcome.WRONG and rules.try_count == 1 and rules.correct_count == 0 and rules.typed == "" and rules.selected_tile == -1 and carts_kept, "an unknown ending adds a try and keeps the carts")

func _test_submit_repeated(runner: Node) -> void:
	var rules = _started(3)
	_type(rules, "bab")
	rules.submit()
	_type(rules, "bab")
	runner.assert_true(rules.submit() == Rr2WordMineRules.Outcome.WRONG and rules.answered_tiles.size() == 1, "an ending already answered is wrong")

func _test_pick_correct(runner: Node) -> void:
	var rules = _started(1)
	var index = _index_of(rules.current, true)
	var outcome = rules.pick(index)
	runner.assert_true(outcome == Rr2WordMineRules.Outcome.CORRECT and rules.correct_count == 1 and rules.try_count == 1 and not rules.current.tiles[index].present and rules.answered_tiles == [index], "a correct pick is counted and removes the tile")

func _test_pick_wrong(runner: Node) -> void:
	var rules = _started(1)
	var index = _index_of(rules.current, false)
	var outcome = rules.pick(index)
	runner.assert_true(outcome == Rr2WordMineRules.Outcome.WRONG and rules.correct_count == 0 and rules.try_count == 1 and not rules.current.tiles[index].present and rules.answered_tiles.is_empty(), "a wrong pick adds a try and removes the tile")

func _test_pick_ignored(runner: Node) -> void:
	var rules = _started(1)
	var index = _index_of(rules.current, false)
	rules.pick(index)
	rules.level_complete = true
	var before = _snapshot(rules)
	var ignored = [index, -1, 6].all(func(tile_index): return rules.pick(tile_index) == Rr2WordMineRules.Outcome.IGNORED)
	runner.assert_true(ignored and _snapshot(rules) == before, "gone and out of range picks change nothing")
	var typing = _started(3)
	var typing_before = _snapshot(typing)
	runner.assert_true(typing.pick(0) == Rr2WordMineRules.Outcome.IGNORED and _snapshot(typing) == typing_before, "picking on level 3 changes nothing")

func _test_completed_scores(runner: Node) -> void:
	var picking = _started(1)
	picking.load_progress(7, 9, 0, 0, true)
	picking.pick(_index_of(picking.current, true))
	runner.assert_true(not picking.level_complete and picking.correct_count == 1 and picking.try_count == 1, "a pick after completion restarts the scores")
	var typing = _started(3)
	typing.load_progress(7, 9, 0, 0, true)
	_type(typing, "zzz")
	typing.submit()
	runner.assert_true(not typing.level_complete and typing.correct_count == 0 and typing.try_count == 1, "a submit after completion restarts the scores")

func _test_move_table(runner: Node) -> void:
	var rules = _started(1)
	var holds = true
	for mask in 64:
		for ii in 6:
			rules.current.tiles[ii].present = mask & (1 << ii) != 0
		for from in 6:
			for direction in 4:
				var expected = from
				for digit in EXPECTED_MOVES[from][direction]:
					if rules.current.tiles[int(digit)].present:
						expected = int(digit)
						break
				rules.selected_tile = from
				holds = holds and rules.move_selection(direction) == expected and rules.selected_tile == expected
	runner.assert_true(holds, "arrows follow the movement table and skip gone tiles")
	var typing = _started(3)
	runner.assert_true(typing.move_selection(Rr2WordMineRules.Direction.RIGHT) == -1 and typing.selected_tile == -1, "arrows do nothing on level 3")

func _test_move_without_selection(runner: Node) -> void:
	var rules = _started(1)
	rules.current.tiles[0].present = false
	rules.current.tiles[1].present = false
	var holds = true
	for direction in 4:
		rules.selected_tile = -1
		holds = holds and rules.move_selection(direction) == 2
	runner.assert_true(holds, "any arrow without a selection selects the first present tile")

func _test_restore_selection(runner: Node) -> void:
	var rules = _started(1)
	rules.current.tiles[5].present = false
	rules.current.tiles[0].present = false
	runner.assert_true(rules.restore_selection(3) == 3 and rules.restore_selection(5) == 1 and rules.selected_tile == 1 and rules.restore_selection(-1) == -1, "restoring keeps the tile or takes the next present one")

func _test_correct_tile_left(runner: Node) -> void:
	for level in 3:
		var rules = _started(level)
		var answers = 1 if level == 0 else 3
		var holds = true
		for ii in answers:
			holds = holds and rules.has_correct_tile_left() and rules.first_correct_tile() == _index_of(rules.current, true)
			rules.pick(rules.first_correct_tile())
		runner.assert_true(holds and not rules.has_correct_tile_left() and rules.first_correct_tile() == -1, "level " + str(level) + " runs out of correct tiles")
	var typing = _started(3)
	for ending in ["bab", "cec", "did"]:
		_type(typing, ending)
		typing.submit()
	runner.assert_true(not typing.has_correct_tile_left(), "level 3 runs out after three endings")

func _test_reward_due(runner: Node) -> void:
	var rules = _started(0)
	var holds = true
	for ii in 3:
		holds = holds and not rules.reward_due()
		rules.pick(_index_of(rules.current, true))
		if ii < 2:
			rules.new_round()
			holds = holds and rules.answered_tiles.size() == ii + 1
	holds = holds and rules.reward_due()
	rules.new_round()
	runner.assert_true(holds and not rules.reward_due() and rules.answered_tiles.is_empty(), "the third answer is rewarded across compound rounds")

func _test_add_item(runner: Node) -> void:
	var rules = _rules(0)
	var results: Array = []
	for ii in 10:
		results.append(rules.add_item())
	runner.assert_true(results.count(true) == 1 and results[9] and rules.item_count == 10, "only the tenth item reports a full set")

func _test_convert_items(runner: Node) -> void:
	var rules = _rules(0)
	rules.load_progress(0, 0, 10, 0, false)
	var first = rules.convert_items_to_gem()
	var after_first = rules.item_count == 0 and rules.gem_count == 1 and not rules.level_complete
	var second = rules.convert_items_to_gem()
	var third = rules.convert_items_to_gem()
	runner.assert_true(not first and after_first and not second and third and rules.level_complete and rules.gem_count == 0, "the third gem completes the level")

func _test_next_level(runner: Node) -> void:
	var levels = [0, 1, 2, 3].map(func(level): return _rules(level).next_level())
	runner.assert_true(levels == [1, 2, 3, 3], "the next level stops at 3")

func _test_demo_rounds(runner: Node) -> void:
	var compound = _rules(0).demo_round()
	runner.assert_true(compound.target_index == 24 and compound.shown == _words.compound_pairs()[24][0] and not compound.blank_first and compound.tiles.size() == 6 and compound.tiles[3].correct and compound.tiles[3].source_record == 49 and _tiles_where(compound, false).size() == 5, "the compound demo puts the answer on tile 3")
	var expected = {1: {2: 3, 3: 25, 5: 1}, 2: {2: 3, 3: 5, 5: 1}}
	for level in expected:
		var family = _rules(level).demo_round()
		var holds = family.target_index == level - 1 and family.tiles.size() == 6 and _tiles_where(family, false).size() == 3
		for tile_index in expected[level]:
			var tile = family.tiles[tile_index]
			holds = holds and tile.correct and tile.source_record == expected[level][tile_index]
		runner.assert_true(holds, "the level " + str(level) + " demo places its records")
	var typing = _rules(3).demo_round()
	runner.assert_true(typing.target_index == 16 and typing.max_letters == 3 and typing.tiles.size() == 3, "the typing demo uses pattern 16")

func _test_determinism(runner: Node) -> void:
	for level in 4:
		var first = _rules(level)
		var second = _rules(level)
		var holds = true
		for ii in 20:
			holds = holds and _describe(first.new_round()) == _describe(second.new_round())
		runner.assert_true(holds, "level " + str(level) + " repeats with the same seed")

func _test_starved_source(runner: Node) -> void:
	var records = [{"sound_id": 0, "word": "xb"}, {"sound_id": 0, "word": "zb"}, {"sound_id": 0, "word": "xbzb"}, {"sound_id": 0, "word": "zc"}, {"sound_id": 0, "word": "xbzc"}, {"sound_id": 0, "word": "zd"}, {"sound_id": 0, "word": "xbzd"}]
	var starved = Rr2Words.create({
		"word_mine_compound_pairs": [["qb", "qc"]],
		"word_mine_family_words": {"level_1": [records, records]},
		"word_mine_family_fragments": {"level_1": [[], []]},
	})
	var empty = Rr2Words.create({})
	var holds = true
	for source in [starved, empty]:
		for level in 4:
			var rules = Rr2WordMineRules.create(level, source, RandomNumberGenerator.new())
			holds = holds and rules.new_round() == null and rules.demo_round() == null
	runner.assert_true(holds, "a word source too small for a round gives null")
