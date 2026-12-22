extends RefCounted

const Outcome = RrkCanoeMatchPick.Outcome
const Category = RrkCanoeMatchRules.Category
const Kind = RrkCanoeMatchRules.Kind

const SEED = 3232
const TRIALS = 200
const LOWERCASE_SET = "abcdefghijk"
const LOOKALIKE_PAIRS = "lmnopqrstuvwxyzlnm"
const PAIR_CASE_SET = "ABCDEFGHIJKLMN"
const REVERSIBLE = [15, 51, 16, 61, 26, 62, 27, 72, 37, 73, 48, 84]
const EXCLUDED = [55, 60, 66, 70, 77, 80, 88, 90, 99]
const TABLES = {
	"lowercase_set": LOWERCASE_SET,
	"lookalike_pairs": LOOKALIKE_PAIRS,
	"pair_case_set": PAIR_CASE_SET,
	"reversible_numbers": REVERSIBLE,
	"excluded_numbers": EXCLUDED,
}

func run(runner: Node) -> void:
	_test_category_bag(runner)
	_test_level(runner)
	_test_deal(runner)
	_test_numbers(runner)
	_test_letters(runner)
	_test_shapes(runner)
	_test_objects(runner)
	_test_outcomes(runner)
	_test_swapped_hint(runner)
	_test_reward_step(runner)

func _random() -> RandomNumberGenerator:
	var random = RandomNumberGenerator.new()
	random.seed = SEED
	return random

func _rules() -> RrkCanoeMatchRules:
	return RrkCanoeMatchRules.new(_random(), TABLES)

func _dealer() -> RrkCanoeMatchDealer:
	return RrkCanoeMatchDealer.new(_random(), TABLES)

func _test_category_bag(runner: Node) -> void:
	var rules = _rules()
	var categories: Array = []
	for trial in TRIALS:
		categories.append(rules.deal(1).category)
	var repeated = false
	for ii in range(1, categories.size()):
		repeated = repeated or categories[ii] == categories[ii - 1]
	var first_bag = categories.slice(0, 4)
	first_bag.sort()
	runner.assert_true(not repeated and first_bag == [0, 1, 2, 3], "R1 the category bag never deals the same category twice in a row")

func _test_level(runner: Node) -> void:
	var record = RrkProgress.new_record()
	var levels: Array = []
	for counter in [0, 2, 3, 6, 9, 11, 12]:
		RrkProgress.set_counter(record, 1, counter)
		levels.append(RrkProgress.level(record, 1, false))
	RrkProgress.set_practice_level(record, 1, 2)
	var practice_level = RrkProgress.level(record, 1, true)
	var dealt_level = _rules().deal(practice_level).level
	runner.assert_true(levels == [1, 1, 2, 3, 4, 4, 4] and practice_level == 2 and dealt_level == 2, "R2 level follows the counter, or the practice level")

func _test_deal(runner: Node) -> void:
	var rules = _rules()
	var coupled = true
	for trial in TRIALS:
		var dealt = rules.deal(trial % 4 + 1)
		var counts = {}
		for card in dealt.cards:
			var key = Vector2i(card.first, card.second)
			counts[key] = counts.get(key, 0) + 1
		coupled = coupled and dealt.cards.size() == 10 and counts.values().all(func(count): return count % 2 == 0)
		var colored = dealt.category == Category.LETTERS or dealt.category == Category.NUMBERS
		coupled = coupled and dealt.color >= 0 and dealt.color < 3 and (colored or dealt.color == 0)
	runner.assert_true(coupled, "R3 every deal has ten cards forming five matching couples")

func _firsts(pairs: Array[Vector2i]) -> Array:
	return pairs.map(func(pair): return pair.x)

func _different(values: Array) -> bool:
	var seen = {}
	for value in values:
		seen[value] = true
	return seen.size() == values.size()

func _within(values: Array, low: int, high: int) -> bool:
	return values.all(func(value): return value >= low and value <= high)

func _test_numbers(runner: Node) -> void:
	var dealer = _dealer()
	var valid = [true, true, true, true]
	var low_fifth = false
	var high_fifth = false
	for trial in TRIALS:
		var one = _firsts(dealer.numbers(1))
		valid[0] = valid[0] and _different(one) and _within(one, 1, 9)
		var two = _firsts(dealer.numbers(2))
		valid[1] = valid[1] and _different(two) and _within(two.slice(0, 4), 10, 20) and _within(two.slice(4), 1, 20)
		low_fifth = low_fifth or two[4] < 10
		high_fifth = high_fifth or two[4] >= 10
		var three = _firsts(dealer.numbers(3))
		valid[2] = valid[2] and _different(three) and _within(three.slice(0, 3), 21, 50) and REVERSIBLE.has(three[3])
		valid[2] = valid[2] and three[4] == RrkCanoeMatchDealer.reversed_number(three[3])
		var four = _firsts(dealer.numbers(4))
		valid[3] = valid[3] and _different(four) and _within([four[0], four[1], four[3]], 51, 99)
		valid[3] = valid[3] and not EXCLUDED.has(four[1]) and not EXCLUDED.has(four[3])
		valid[3] = valid[3] and four[2] == RrkCanoeMatchDealer.reversed_number(four[1])
		valid[3] = valid[3] and four[4] == RrkCanoeMatchDealer.reversed_number(four[3])
	runner.assert_true(valid[0] and valid[1] and low_fifth and high_fifth, "R4 numbers at levels 1 and 2 stay in range")
	runner.assert_true(valid[2] and valid[3], "R4 numbers at levels 3 and 4 meet the reversal and exclusion rules")

func _lowercase_index(letter: String) -> int:
	return letter.unicode_at(0) - "a".unicode_at(0) + 26

func _test_letters(runner: Node) -> void:
	var dealer = _dealer()
	var valid = [true, true, true, true]
	for trial in TRIALS:
		var one = _firsts(dealer.letters(1))
		valid[0] = valid[0] and _different(one) and _within(one, 0, 25)
		var two = _firsts(dealer.letters(2))
		var from_set = two.slice(0, 3).all(func(index): return LOWERCASE_SET.contains(String.chr("a".unicode_at(0) + index - 26)))
		var pair_at = range(9).filter(func(pair): return _lowercase_index(LOOKALIKE_PAIRS[pair * 2]) == two[3] and _lowercase_index(LOOKALIKE_PAIRS[pair * 2 + 1]) == two[4])
		valid[1] = valid[1] and _different(two) and from_set and not pair_at.is_empty()
		var three = _firsts(dealer.letters(3))
		valid[2] = valid[2] and _different(three) and _within([three[0], three[2], three[3]], 0, 25) and _within([three[1], three[4]], 26, 51)
		valid[2] = valid[2] and three[4] == three[3] + 26 and three[3] < PAIR_CASE_SET.length()
		var four = _firsts(dealer.letters(4))
		valid[3] = valid[3] and _different(four) and _within(four, 0, 24)
	runner.assert_true(valid[0] and valid[1], "R5 letters at levels 1 and 2 meet case, set, and look-alike rules")
	runner.assert_true(valid[2] and valid[3], "R5 letters at levels 3 and 4 meet case and no-repeat rules")

func _colors(items: Array) -> Array:
	return items.map(func(item): return item / 6)

func _kinds(items: Array) -> Array:
	return items.map(func(item): return item % 6)

func _distinct_items(items: Array) -> bool:
	return _different(_colors(items)) and _different(_kinds(items))

func _test_shapes(runner: Node) -> void:
	var dealer = _dealer()
	var valid = [true, true, true, true]
	for trial in TRIALS:
		var one = dealer.shapes(1)
		valid[0] = valid[0] and _distinct_items(_firsts(one)) and one.all(func(pair): return pair.y == 0)
		var two = dealer.shapes(2)
		var base = [two[0].x, two[0].y]
		if two[1].x == two[0].x:
			base.append(two[1].y)
		else:
			valid[1] = valid[1] and two[1].y == two[0].y
			base.append(two[1].x)
		base.append_array([two[2].x, two[2].y])
		valid[1] = valid[1] and _distinct_items(base)
		valid[1] = valid[1] and _colors([two[3].x, two[3].y]) == _colors([two[2].x, two[2].y])
		valid[1] = valid[1] and two[3].x % 6 != two[3].y % 6 and two[3].y % 6 == two[0].x % 6
		valid[1] = valid[1] and _different(_colors(base + [two[4].x, two[4].y]))
		valid[1] = valid[1] and two[4].x % 6 == two[0].y % 6 and two[4].y % 6 == two[2].x % 6
		var three = dealer.shapes(3)
		valid[2] = valid[2] and _distinct_items([three[0].x, three[0].y, three[1].x, three[1].y, three[2].x])
		valid[2] = valid[2] and three[2].x == three[2].y and three[4] == Vector2i(three[3].y, three[3].x)
		valid[2] = valid[2] and three[3].x % 6 == three[0].x % 6
		var four = dealer.shapes(4)
		valid[3] = valid[3] and four[1] == Vector2i(four[0].y, four[0].x) and four[3] == Vector2i(four[2].y, four[2].x)
		valid[3] = valid[3] and _distinct_items([four[0].x, four[0].y, four[2].x, four[2].y, four[4].x, four[4].y])
	runner.assert_true(valid[0] and valid[1], "R6 shapes at levels 1 and 2 produce the listed pair patterns")
	runner.assert_true(valid[2] and valid[3], "R6 shapes at levels 3 and 4 produce the listed pair patterns")

func _groups(pair: Vector2i) -> Array:
	return [pair.x / 4, pair.y / 4]

func _test_objects(runner: Node) -> void:
	var dealer = _dealer()
	var valid = [true, true, true, true]
	var last_groups = {}
	for trial in TRIALS:
		var one = dealer.objects(1)
		valid[0] = valid[0] and _different(one.map(func(pair): return pair.x / 4)) and one.all(func(pair): return pair.y == 0)
		var two = dealer.objects(2)
		var slots = _groups(two[0])
		var third = two[1].y if two[1].x == two[0].x else two[1].x
		valid[1] = valid[1] and (two[1].x == two[0].x or two[1].y == two[0].y)
		slots.append(third / 4)
		slots.append_array(_groups(two[2]))
		valid[1] = valid[1] and _different(slots) and _groups(two[3]) == _groups(two[2]) and _groups(two[4]) == [slots[1], slots[3]]
		valid[1] = valid[1] and _different([two[0].x, two[0].y, third, two[2].x, two[2].y, two[3].x, two[3].y, two[4].x, two[4].y])
		var three = dealer.objects(3)
		valid[2] = valid[2] and three[1] == Vector2i(three[0].y, three[0].x) and three[2].x == three[2].y
		slots = _groups(three[0]) + [three[2].x / 4] + _groups(three[3])
		valid[2] = valid[2] and _different(slots) and _groups(three[4]) == [slots[4], slots[0]]
		valid[2] = valid[2] and _different([three[0].x, three[0].y, three[3].x, three[3].y, three[4].x, three[4].y])
		var four = dealer.objects(4)
		slots = _groups(four[0]) + _groups(four[2])
		valid[3] = valid[3] and four[1] == Vector2i(four[0].y, four[0].x) and _groups(four[3]) == _groups(four[2])
		valid[3] = valid[3] and _different([four[2].x, four[2].y, four[3].x, four[3].y])
		valid[3] = valid[3] and four[4].x / 4 == four[4].y / 4 and four[4].x != four[4].y
		slots.append(four[4].x / 4)
		valid[3] = valid[3] and _different(slots)
		last_groups[four[4].x / 4] = true
	runner.assert_true(valid[0] and valid[1], "R7 objects at levels 1 and 2 produce the listed group patterns")
	runner.assert_true(valid[2] and valid[3], "R7 objects at levels 3 and 4 produce the listed group patterns")
	runner.assert_true(not last_groups.has(3) and last_groups.size() == 4, "R7 group 3 is never the last slot at level 4")

func _cells_of(dealt: RrkCanoeMatchRound, card: RrkCanoeMatchCard) -> Array:
	return range(10).filter(func(cell): return dealt.cards[cell].matches(card))

func _other_cell(dealt: RrkCanoeMatchRound, cell: int) -> int:
	return range(10).filter(func(other): return not dealt.cards[other].matches(dealt.cards[cell]))[0]

func _test_outcomes(runner: Node) -> void:
	var rules = _rules()
	var before = rules.pick(0).outcome == Outcome.IGNORED
	var dealt = rules.deal(1)
	var wrong = _other_cell(dealt, 0)
	var first = rules.pick(0)
	var again = rules.pick(0)
	var mismatch = rules.pick(wrong)
	runner.assert_true(before and first.outcome == Outcome.FIRST and first.cells == [0] and again.outcome == Outcome.IGNORED, "R8 the first pick is remembered and an open cell is ignored")
	runner.assert_true(mismatch.outcome == Outcome.MISMATCH and mismatch.cells == [0, wrong], "R8 different cards mismatch and close")
	var outcomes: Array = []
	var done = {}
	for cell in 10:
		if done.has(cell):
			continue
		var partner = _cells_of(dealt, dealt.cards[cell]).filter(func(other): return other != cell and not done.has(other))[0]
		rules.pick(cell)
		outcomes.append(rules.pick(partner).outcome)
		done[cell] = true
		done[partner] = true
	var expected = [Outcome.MATCH, Outcome.MATCH, Outcome.MATCH, Outcome.MATCH, Outcome.LAST_MATCH]
	var closed = range(10).all(func(cell): return rules.pick(cell).outcome == Outcome.IGNORED)
	runner.assert_true(outcomes == expected and closed, "R8 four matches, then the fifth ends the round")

func _mirrored_cells(dealt: RrkCanoeMatchRound) -> Array:
	for cell in 10:
		for other in 10:
			var card = dealt.cards[cell]
			if card.first != card.second and dealt.cards[other].mirrors(card):
				return [cell, other]
	return []

func _test_swapped_hint(runner: Node) -> void:
	var rules = _rules()
	var fired = {}
	var limited = true
	for trial in TRIALS:
		var level = trial % 4 + 1
		var dealt = rules.deal(level)
		var cells = _mirrored_cells(dealt)
		if cells.is_empty():
			continue
		var outcomes: Array = []
		for attempt in 3:
			rules.pick(cells[0])
			outcomes.append(rules.pick(cells[1]).outcome)
		var paired = dealt.category == Category.SHAPES or dealt.category == Category.OBJECTS
		if paired and level >= 3:
			limited = limited and outcomes == [Outcome.SWAPPED_HINT, Outcome.SWAPPED_HINT, Outcome.MISMATCH]
			fired[Vector2i(dealt.category, level)] = true
		else:
			limited = limited and outcomes.all(func(outcome): return outcome == Outcome.MISMATCH)
	runner.assert_true(limited and fired.size() == 4, "R9 the swapped hint fires at most twice, for shapes and objects at levels 3 and 4")

func _test_reward_step(runner: Node) -> void:
	var rules = _rules()
	var kinds = [
		rules.reward_step(6, false, true),
		rules.reward_step(12, false, false),
		rules.reward_step(6, false, false),
		rules.reward_step(6, true, false),
		rules.reward_step(0, false, false),
		rules.reward_step(11, true, false),
	]
	var expected = [Kind.PRACTICE, Kind.NONE, Kind.BONUS, Kind.SUPPLY, Kind.SUPPLY, Kind.SUPPLY]
	runner.assert_true(kinds == expected, "R10 the reward step follows practice, the full counter, and the bonus")
