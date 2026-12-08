extends RefCounted

const SEED = 7272
const ROUNDS = 400
const GROUP_COUNTS = [5, 5, 10, 10]
const RECORDS_PER_GROUP = 11
const TARGET_RECORDS = 40
const LONG_TARGET_SHIFT = 20

static func nonsense_word(group_index: int, record_index: int) -> String:
	return "zq" + char(97 + group_index) + char(97 + record_index)

static func synthetic_tables(target_shift: int = 0, records_per_group: int = RECORDS_PER_GROUP) -> Dictionary:
	var levels = {}
	for level in GROUP_COUNTS.size():
		var groups: Array = []
		for group_index in GROUP_COUNTS[level]:
			var records: Array = []
			for record_index in records_per_group:
				records.append({"sound_id": 80000 + group_index * 100 + record_index, "word": nonsense_word(group_index, record_index)})
			groups.append(records)
		levels["level_" + str(level)] = groups
	var targets: Array = []
	for ii in TARGET_RECORDS:
		var group_index = posmod(ii - target_shift, TARGET_RECORDS) / 4
		targets.append({"sound_id": 70000 + ii, "word": nonsense_word(group_index, ii % 4)})
	return {"vowel_pond_word_groups": levels, "vowel_pond_demo_words": targets}

func run(runner: Node) -> void:
	_test_round_size(runner)
	_test_single_sides(runner)
	_test_pair_sides(runner)
	_test_target_excluded(runner)
	_test_group_bag(runner)
	_test_target_index(runner)
	_test_sounds_and_labels(runner)
	_test_shuffle(runner)
	_test_lesson_round(runner)
	_test_round_reset(runner)
	_test_fish_order(runner)
	_test_fish_direction(runner)
	_test_correct_catch(runner)
	_test_unmatched_catch(runner)
	_test_wrong_bucket(runner)
	_test_ignored_catch(runner)
	_test_match_left(runner)
	_test_first_match(runner)
	_test_replay(runner)
	_test_add_items(runner)
	_test_convert_items(runner)
	_test_completed_scores(runner)
	_test_next_level(runner)
	_test_determinism(runner)
	_test_starved_source(runner)

func _rules(level: int, seed_value: int = SEED, tables: Dictionary = {}) -> Rr2VowelPondRules:
	var rng = RandomNumberGenerator.new()
	rng.seed = seed_value
	var word_tables = tables if not tables.is_empty() else synthetic_tables(LONG_TARGET_SHIFT if level == 1 else 0)
	return Rr2VowelPondRules.create(level, Rr2Words.create(word_tables), rng)

func _dealt(level: int) -> Rr2VowelPondRules:
	var rules = _rules(level)
	rules.new_round()
	return rules

func _sided(rules: Rr2VowelPondRules, side: int) -> Array:
	return rules.fish.filter(func(each): return each.side == side)

func _advance_to(rules: Rr2VowelPondRules, side: int) -> Rr2VowelPondFish:
	for ii in Rr2VowelPondRules.FISH_COUNT:
		var shown = rules.next_fish()
		if shown != null and shown.side == side:
			return shown
	return null

func _snapshot(rules: Rr2VowelPondRules) -> Array:
	var present = rules.fish.map(func(each): return each.present)
	return [rules.correct_count, rules.try_count, rules.wrong_streak, rules.level_complete, rules.left_words.duplicate(), rules.right_words.duplicate(), present]

func _round_signature(rules: Rr2VowelPondRules) -> Array:
	return [rules.group, rules.target_index, rules.fish.map(func(each): return [each.group, each.record_index, each.side, each.word])]

func _test_round_size(runner: Node) -> void:
	for level in GROUP_COUNTS.size():
		var rules = _rules(level)
		var valid = true
		for ii in ROUNDS:
			var built = rules.new_round()
			var positions = {}
			for each in rules.fish:
				positions[each.record_index] = true
				valid = valid and each.present and each.word == nonsense_word(each.group, each.record_index) and each.sound_id == 80000 + each.group * 100 + each.record_index
			valid = valid and built and rules.fish.size() == 8 and positions.size() == 8
		runner.assert_true(valid, "vowel pond L%d rounds hold 8 present fish at different record positions" % level)

func _test_single_sides(runner: Node) -> void:
	for level in 3:
		var rules = _rules(level)
		var valid = true
		for ii in ROUNDS:
			rules.new_round()
			var matching = _sided(rules, 1)
			var others = _sided(rules, 0)
			valid = valid and matching.size() == 3 and others.size() == 5 and _sided(rules, 2).is_empty()
			valid = valid and matching.all(func(each): return each.group == rules.group)
			valid = valid and others.all(func(each): return each.group != rules.group)
		runner.assert_true(valid, "vowel pond L%d has 3 fish of the group and 5 of others" % level)

func _test_pair_sides(runner: Node) -> void:
	var rules = _rules(3)
	var valid = true
	for ii in ROUNDS:
		rules.new_round()
		var long_fish = _sided(rules, 1)
		var short_fish = _sided(rules, 2)
		var others = _sided(rules, 0)
		valid = valid and long_fish.size() == 3 and short_fish.size() == 3 and others.size() == 2
		valid = valid and long_fish.all(func(each): return each.group == rules.group + 5)
		valid = valid and short_fish.all(func(each): return each.group == rules.group)
		valid = valid and others.all(func(each): return each.group != rules.group and each.group != rules.group + 5)
		valid = valid and others.size() == 2 and others[0].group != others[1].group
	runner.assert_true(valid, "vowel pond L3 splits 3 long, 3 short, and 2 other groups")

func _test_target_excluded(runner: Node) -> void:
	for level in 3:
		var rules = _rules(level)
		var valid = true
		for ii in ROUNDS:
			rules.new_round()
			var target = rules.target_word()
			valid = valid and target.begins_with("zq" + char(97 + rules.group))
			valid = valid and _sided(rules, 1).all(func(each): return each.word != target)
		runner.assert_true(valid, "vowel pond L%d matching fish never show the target word" % level)

func _test_group_bag(runner: Node) -> void:
	for level in GROUP_COUNTS.size():
		var rules = _rules(level)
		var bag_size = 10 if level == 2 else 5
		var valid = true
		for ii in 6:
			var seen = {}
			for jj in bag_size:
				rules.new_round()
				seen[rules.group] = true
			valid = valid and seen.size() == bag_size and seen.keys().max() == bag_size - 1
		runner.assert_true(valid, "vowel pond L%d draws every group once before repeating" % level)

func _test_target_index(runner: Node) -> void:
	for level in 3:
		var rules = _rules(level)
		var offsets = {}
		for ii in ROUNDS:
			rules.new_round()
			offsets[rules.target_index - rules.group * 4 - (20 if level == 1 else 0)] = true
		var keys = offsets.keys()
		keys.sort()
		runner.assert_true(keys == [0, 1, 2] and rules.target_sound_id() == 70000 + rules.target_index, "vowel pond L%d target is one of the group's 3 records" % level)
	var pair = _dealt(3)
	runner.assert_true(pair.target_index == -1 and pair.target_word() == "" and pair.target_sound_id() == -1, "vowel pond L3 has no target word")

func _test_sounds_and_labels(runner: Node) -> void:
	for level in GROUP_COUNTS.size():
		var rules = _rules(level)
		var valid = true
		for ii in 20:
			rules.new_round()
			var group = rules.group
			var actual = [rules.vowel(), rules.is_long(), rules.label_track(1), rules.label_track(2)]
			var expected = [[group, false, group, -1], [group, true, group + 5, -1], [group % 5, group >= 5, group, -1], [group, true, group + 5, group]]
			valid = valid and actual == expected[level]
			if level == 3:
				valid = valid and not rules.is_long(2)
		runner.assert_true(valid, "vowel pond L%d vowel, length, and label tracks" % level)

func _test_shuffle(runner: Node) -> void:
	for level in GROUP_COUNTS.size():
		var rules = _rules(level)
		var positions = {}
		for ii in ROUNDS:
			rules.new_round()
			for jj in rules.fish.size():
				if rules.fish[jj].side != 0:
					positions[jj] = true
		runner.assert_true(positions.size() == 8, "vowel pond L%d shuffles matching fish into every position" % level)

func _test_lesson_round(runner: Node) -> void:
	for level in GROUP_COUNTS.size():
		var rules = _rules(level)
		var valid = true
		for ii in 40:
			valid = valid and rules.lesson_round() and rules.fish.size() == 8 and rules.fish[0].side == 1
			var group = rules.group
			valid = valid and rules.new_round(true) and rules.group == group
		runner.assert_true(valid, "vowel pond L%d lesson round starts on a match and repeats its group" % level)

func _test_round_reset(runner: Node) -> void:
	var rules = _dealt(0)
	_advance_to(rules, 1)
	rules.catch_fish(1)
	_advance_to(rules, 0)
	rules.catch_fish(1)
	for ii in Rr2VowelPondRules.FISH_COUNT:
		rules.next_fish()
	rules.item_count = 4
	rules.gem_count = 2
	rules.new_round()
	runner.assert_true(rules.left_words.is_empty() and rules.right_words.is_empty() and rules.current_fish == -1, "vowel pond new round empties lists and cursor")
	runner.assert_true([rules.correct_count, rules.try_count, rules.item_count, rules.gem_count, rules.wrong_streak] == [1, 2, 4, 2, 1], "vowel pond new round keeps counters and streak")
	var first = rules.next_fish()
	runner.assert_true(rules.current_fish == 0 and not first.from_left, "vowel pond new round restarts from the right")

func _test_fish_order(runner: Node) -> void:
	var rules = _dealt(0)
	var order: Array = []
	for ii in 10:
		rules.next_fish()
		order.append(rules.current_fish)
	runner.assert_true(order == [0, 1, 2, 3, 4, 5, 6, 7, 0, 1], "vowel pond fish appear in round order and wrap")
	rules.fish[2].present = false
	rules.fish[3].present = false
	rules.next_fish()
	runner.assert_true(rules.current_fish == 4, "vowel pond skips removed fish")
	for each in rules.fish:
		each.present = false
	runner.assert_true(rules.next_fish() == null, "vowel pond has no next fish when all are removed")

func _test_fish_direction(runner: Node) -> void:
	var rules = _dealt(0)
	var directions: Array = []
	for ii in 24:
		directions.append(rules.next_fish().from_left)
	var expected: Array = []
	for ii in 24:
		expected.append(ii >= 8 and ii < 16)
	runner.assert_true(directions == expected, "vowel pond passes alternate right, left, right")

func _test_correct_catch(runner: Node) -> void:
	var rules = _dealt(0)
	rules.wrong_streak = 1
	var shown = _advance_to(rules, 1)
	var outcome = rules.catch_fish(1)
	runner.assert_true(outcome == Rr2VowelPondRules.Outcome.CORRECT and rules.correct_count == 1 and rules.try_count == 1, "vowel pond correct catch counts")
	runner.assert_true(not shown.present and rules.left_words == [shown.word] and rules.right_words.is_empty() and rules.wrong_streak == 0, "vowel pond correct catch removes and lists the fish")
	var pair = _dealt(3)
	var short_fish = _advance_to(pair, 2)
	runner.assert_true(pair.catch_fish(2) == Rr2VowelPondRules.Outcome.CORRECT and pair.right_words == [short_fish.word], "vowel pond L3 lists on the right")

func _test_unmatched_catch(runner: Node) -> void:
	var rules = _dealt(0)
	var shown = _advance_to(rules, 0)
	var outcome = rules.catch_fish(1)
	runner.assert_true(outcome == Rr2VowelPondRules.Outcome.WRONG and [rules.correct_count, rules.try_count, rules.wrong_streak] == [0, 1, 1] and not shown.present, "vowel pond unmatched fish is wrong and removed")

func _test_wrong_bucket(runner: Node) -> void:
	for side in [1, 2]:
		var rules = _dealt(3)
		var shown = _advance_to(rules, side)
		var outcome = rules.catch_fish(3 - side)
		runner.assert_true(outcome == Rr2VowelPondRules.Outcome.WRONG and shown.present and rules.try_count == 1 and rules.wrong_streak == 1, "vowel pond L3 keeps a side %d fish put in the wrong bucket" % side)

func _test_ignored_catch(runner: Node) -> void:
	var rules = _dealt(0)
	rules.level_complete = true
	rules.correct_count = 5
	rules.try_count = 6
	var before = _snapshot(rules)
	var ignored = rules.catch_fish(1) == Rr2VowelPondRules.Outcome.IGNORED
	rules.next_fish()
	before = _snapshot(rules)
	for side in [0, 2, 3]:
		ignored = ignored and rules.catch_fish(side) == Rr2VowelPondRules.Outcome.IGNORED
	runner.assert_true(ignored and _snapshot(rules) == before, "vowel pond ignores no fish and bad sides")
	rules.fish[rules.current_fish].present = false
	before = _snapshot(rules)
	runner.assert_true(rules.catch_fish(1) == Rr2VowelPondRules.Outcome.IGNORED and _snapshot(rules) == before, "vowel pond ignores a removed fish")

func _test_match_left(runner: Node) -> void:
	for level in [0, 3]:
		var rules = _dealt(level)
		var needed = 6 if level == 3 else 3
		var left: Array = []
		var caught = 0
		while caught < needed:
			var shown = rules.next_fish()
			if shown.side != 0:
				rules.catch_fish(shown.side)
				caught += 1
				left.append(rules.has_match_left())
		runner.assert_true(left.slice(0, needed - 1).all(func(each): return each) and not left[needed - 1], "vowel pond L%d runs out of matches after %d" % [level, needed])

func _test_first_match(runner: Node) -> void:
	var rules = _dealt(0)
	rules.lesson_round()
	runner.assert_true(rules.first_match_from_current() == rules.fish[0], "vowel pond first match before any fish")
	rules.next_fish()
	rules.next_fish()
	runner.assert_true(rules.first_match_from_current() == rules.fish[1], "vowel pond first match includes the current fish")
	rules.fish[1].present = false
	rules.fish[2].present = false
	runner.assert_true(rules.first_match_from_current() == rules.fish[0], "vowel pond first match wraps")
	rules.fish[0].present = false
	runner.assert_true(rules.first_match_from_current() == null, "vowel pond no match gives null")

func _test_replay(runner: Node) -> void:
	var rules = _dealt(0)
	rules.wrong_streak = 1
	var early = rules.consume_replay()
	rules.wrong_streak = 2
	var due = rules.consume_replay()
	runner.assert_true(not early and due and rules.wrong_streak == 0, "vowel pond replays after two wrong")
	var pair = _dealt(3)
	pair.wrong_streak = 3
	runner.assert_true(not pair.consume_replay(), "vowel pond L3 never replays")

func _test_add_items(runner: Node) -> void:
	for level in [0, 3]:
		var rules = _rules(level)
		var step = 2 if level == 3 else 1
		var results: Array = []
		for ii in 10 / step:
			results.append(rules.add_items())
		runner.assert_true(rules.item_count == 10 and results.back() and not results.slice(0, -1).has(true), "vowel pond L%d adds %d and reports 10" % [level, step])

func _test_convert_items(runner: Node) -> void:
	var rules = _rules(0)
	var results: Array = []
	var complete: Array = []
	var gems: Array = []
	for ii in 3:
		rules.item_count = 10
		results.append(rules.convert_items_to_gem())
		complete.append(rules.level_complete)
		gems.append([rules.item_count, rules.gem_count])
	runner.assert_true(results == [false, false, true] and complete == [false, false, true] and gems == [[0, 1], [0, 2], [0, 0]], "vowel pond third gem completes the level")

func _test_completed_scores(runner: Node) -> void:
	var rules = _dealt(0)
	rules.load_progress(9, 12, 3, 1, true)
	runner.assert_true([rules.correct_count, rules.try_count, rules.item_count, rules.gem_count, rules.level_complete] == [9, 12, 3, 1, true], "vowel pond loads progress")
	_advance_to(rules, 1)
	rules.catch_fish(1)
	runner.assert_true([rules.correct_count, rules.try_count, rules.item_count, rules.gem_count, rules.level_complete] == [1, 1, 3, 1, false], "vowel pond first catch after completion restarts scores")

func _test_next_level(runner: Node) -> void:
	var levels: Array = []
	for level in GROUP_COUNTS.size():
		levels.append(_rules(level).next_level())
	runner.assert_true(levels == [1, 2, 3, 3], "vowel pond next level stops at 3")

func _test_determinism(runner: Node) -> void:
	for level in GROUP_COUNTS.size():
		var first = _rules(level)
		var second = _rules(level)
		var same = true
		for ii in 20:
			first.new_round()
			second.new_round()
			same = same and _round_signature(first) == _round_signature(second)
		runner.assert_true(same, "vowel pond L%d repeats rounds for a seed" % level)

func _test_starved_source(runner: Node) -> void:
	for level in GROUP_COUNTS.size():
		var short_groups = _rules(level, SEED, synthetic_tables(0, 4))
		var empty = _rules(level, SEED, {"vowel_pond_word_groups": {}})
		runner.assert_true(not short_groups.new_round() and not short_groups.lesson_round() and not empty.new_round(), "vowel pond L%d gives up on a starved word source" % level)
