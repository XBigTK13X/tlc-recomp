extends RefCounted

const SEED = 2727
const DEALS = 600
const SECOND_LETTERS = ["j", "k", "q", "v", "x", "z"]
const LETTERS = "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
const BALE = Rr2Dancer.Place.BALE
const HELD = Rr2Dancer.Place.HELD
const FLOOR = Rr2Dancer.Place.FLOOR
const Action = Rr2DanceRules.Action
const Placement = Rr2DanceRules.Placement

static func synthetic_names(tail: String) -> Array:
	var names: Array = []
	for letter in LETTERS:
		for ii in SECOND_LETTERS.size():
			names.append({"name": letter + SECOND_LETTERS[ii] + tail, "suffix": ii % 3})
	return names

static func synthetic_tables() -> Dictionary:
	return {"dance_names": {"levels_0_1": synthetic_names("zq"), "levels_2_3": synthetic_names("qz")}}

func run(runner: Node) -> void:
	_test_deal_shape(runner)
	_test_sound_key_index(runner)
	_test_consecutive_letters(runner)
	_test_different_letters(runner)
	_test_shared_letter(runner)
	_test_pair_letters(runner)
	_test_dancer_order(runner)
	_test_kinds(runner)
	_test_ranks(runner)
	_test_dances(runner)
	_test_held_presses(runner)
	_test_step(runner)
	_test_mistake_cap(runner)
	_test_highlighted_letters(runner)
	_test_board_letters(runner)

func _rules(level: int, seed_value: int = SEED) -> Rr2DanceRules:
	var rng = RandomNumberGenerator.new()
	rng.seed = seed_value
	return Rr2DanceRules.create(level, Rr2Words.create(synthetic_tables()), rng)

func _dealt(level: int = 0) -> Rr2DanceRules:
	var rules = _rules(level)
	rules.deal()
	return rules

func _first_letters(rules: Rr2DanceRules) -> Array:
	var letters = rules.dancers.map(func(dancer): return dancer.name.left(1))
	letters.sort()
	return letters

func _distinct(values: Array) -> int:
	var seen: Dictionary = {}
	for value in values:
		seen[value] = true
	return seen.size()

func _places(rules: Rr2DanceRules) -> Array:
	return rules.dancers.map(func(dancer): return [dancer.column, dancer.place])

func _place_selected(rules: Rr2DanceRules, index: int, column: int) -> Rr2DanceRules.Action:
	rules.select(index)
	return rules.press_floor(column)

func _place_swapped(rules: Rr2DanceRules) -> void:
	var targets = [1, 0, 2, 3]
	for rank in Rr2DanceRules.DANCER_COUNT:
		var index = rules.dancer_with_rank(rank)
		if rules.dancers[index].place != FLOOR:
			_place_selected(rules, index, targets[rank])

func _test_deal_shape(runner: Node) -> void:
	for level in 4:
		var rules = _rules(level)
		var shaped = true
		for ii in 50:
			rules.deal()
			shaped = shaped and rules.dancers.size() == 4 and rules.selected == 0 and rules.mistakes == 0
			shaped = shaped and _places(rules) == [[0, BALE], [1, BALE], [2, BALE], [3, BALE]]
			shaped = shaped and _distinct(rules.dancers.map(func(dancer): return dancer.name)) == 4
		runner.assert_true(shaped, "dance L%d deals four different dancers on the bales" % level)

func _test_sound_key_index(runner: Node) -> void:
	var tables = synthetic_tables().dance_names
	for level in 4:
		var rules = _dealt(level)
		var names: Array = tables["levels_2_3" if level >= 2 else "levels_0_1"]
		var matching = rules.dancers.all(func(dancer): return names[dancer.sound_key_index].name == dancer.name)
		runner.assert_true(matching, "dance L%d sound key index is the list index" % level)

func _test_consecutive_letters(runner: Node) -> void:
	var rules = _rules(0)
	var consecutive = true
	var uses: Dictionary = {}
	var start_count = LETTERS.length() - 3
	for ii in start_count * 2:
		rules.deal()
		var letters = _first_letters(rules)
		var start = LETTERS.find(letters[0])
		for jj in letters.size():
			consecutive = consecutive and letters[jj] == LETTERS[start + jj]
		uses[start] = uses.get(start, 0) + 1
	runner.assert_true(consecutive, "dance L0 deals consecutive first letters")
	runner.assert_true(uses.size() == start_count and uses.values().all(func(count): return count == 2), "dance L0 uses each start at most twice")
	rules.deal()
	runner.assert_true(rules.dancers.size() == 4, "dance L0 resets the marks when no start is left")
	var cleared = _rules(0)
	var overused = false
	var counts: Dictionary = {}
	for ii in start_count * 4:
		if ii % 10 == 0:
			cleared.clear_marks()
			counts.clear()
		cleared.deal()
		var first = _first_letters(cleared)[0]
		counts[first] = counts.get(first, 0) + 1
		overused = overused or counts[first] > 2
	runner.assert_true(not overused, "dance L0 start limit holds after clearing marks")

func _test_different_letters(runner: Node) -> void:
	var rules = _rules(1)
	var different = true
	var seen: Dictionary = {}
	for ii in DEALS:
		rules.deal()
		var letters = _first_letters(rules)
		different = different and _distinct(letters) == 4
		for letter in letters:
			seen[letter] = true
	runner.assert_true(different and seen.size() == LETTERS.length(), "dance L1 deals four different first letters from the whole alphabet")

func _test_shared_letter(runner: Node) -> void:
	var rules = _rules(2)
	var shared = true
	var letters_seen: Dictionary = {}
	var names_seen: Dictionary = {}
	for ii in DEALS * 3:
		rules.deal()
		var letters = _first_letters(rules)
		shared = shared and _distinct(letters) == 1
		letters_seen[letters[0]] = true
		for dancer in rules.dancers:
			names_seen[dancer.name] = true
	runner.assert_true(shared and not letters_seen.has("Q") and not letters_seen.has("X"), "dance L2 shares one first letter, never Q or X")
	runner.assert_eq(names_seen.size(), (LETTERS.length() - 2) * SECOND_LETTERS.size(), "dance L2 can draw every name of a letter")

func _test_pair_letters(runner: Node) -> void:
	var rules = _rules(3)
	var paired = true
	var mixed = false
	for ii in DEALS:
		rules.deal()
		var letters = _first_letters(rules)
		paired = paired and _distinct(letters) <= 3 and not letters.has("Q") and not letters.has("X")
		mixed = mixed or _distinct(letters) == 3
	runner.assert_true(paired and mixed, "dance L3 shares a first letter between at least two")

func _test_dancer_order(runner: Node) -> void:
	var rules = _rules(1)
	var reached: Dictionary = {}
	var sorted_deal = false
	for ii in DEALS:
		rules.deal()
		var ranks = rules.dancers.map(func(dancer): return dancer.rank)
		for jj in ranks.size():
			reached[Vector2i(jj, ranks[jj])] = true
		sorted_deal = sorted_deal or ranks == [0, 1, 2, 3]
	runner.assert_true(reached.size() == 16 and sorted_deal, "dance names reach every dancer, sorted deals included")

func _test_kinds(runner: Node) -> void:
	var rules = _rules(0)
	var kinds: Array = [{}, {}, {}]
	for ii in DEALS:
		rules.deal()
		for dancer in rules.dancers:
			var suffix = SECOND_LETTERS.find(dancer.name.substr(1, 1)) % 3
			kinds[suffix][dancer.kind] = true
	for suffix in 3:
		var found: Array = kinds[suffix].keys()
		found.sort()
		runner.assert_eq(found, [[0, 1, 3], [0, 1, 2], [0, 1]][suffix], "dance kinds for suffix %d" % suffix)

func _test_ranks(runner: Node) -> void:
	for level in 4:
		var rules = _rules(level)
		var ordered = true
		for ii in 50:
			rules.deal()
			var names: Array = []
			for rank in 4:
				var index = rules.dancer_with_rank(rank)
				ordered = ordered and index >= 0
				names.append(rules.dancers[index].name.left(2).to_lower())
			var expected = names.duplicate()
			expected.sort()
			ordered = ordered and names == expected
		runner.assert_true(ordered, "dance L%d ranks by first then second letter" % level)

func _test_dances(runner: Node) -> void:
	var rules = _rules(0)
	var complete = true
	for ii in 5:
		var seen: Array = []
		for jj in Rr2DanceRules.DANCE_COUNT:
			rules.deal()
			seen.append(rules.dance)
		seen.sort()
		complete = complete and seen == range(Rr2DanceRules.DANCE_COUNT)
	runner.assert_true(complete, "dance takes all eight dances before repeating")

func _test_held_presses(runner: Node) -> void:
	var rules = _dealt()
	var lowered = true
	for column in 4:
		rules.lift()
		lowered = lowered and rules.press_bale(column) == Action.LOWER and rules.dancers[0].place == BALE and rules.dancers[0].column == 0
	runner.assert_true(lowered, "dance any bale press lowers a held dancer")
	rules.lift()
	runner.assert_true(rules.press_floor(3) == Action.SHIFT and rules.dancers[0].column == 1 and rules.dancers[0].place == HELD, "dance floor press elsewhere shifts one step")
	runner.assert_true(rules.press_floor(1) == Action.PLACE and rules.dancers[0].place == FLOOR and rules.dancers[0].column == 1, "dance floor press under a held dancer places")

func _test_step(runner: Node) -> void:
	var rules = _dealt()
	rules.press_floor(3)
	runner.assert_true(rules.selected == 1 and rules.step(1) == Action.SELECT and rules.selected == 2, "dance step selects the next bale")
	rules.select(1)
	rules.press_floor(2)
	runner.assert_true(rules.selected == 2 and rules.step(1) == Action.SELECT and rules.selected == 3, "dance step selects rightwards")
	runner.assert_true(rules.step(1) == Action.NONE and rules.selected == 3, "dance step stops at the last bale")
	runner.assert_true(rules.step(-1) == Action.SELECT and rules.selected == 2, "dance step selects leftwards")
	var held = _dealt()
	held.lift()
	runner.assert_true(held.step(-1) == Action.NONE and held.dancers[0].column == 0, "dance held step stops at column 0")
	var shifted = true
	for ii in 3:
		shifted = shifted and held.step(1) == Action.SHIFT
	runner.assert_true(shifted and held.step(1) == Action.NONE and held.dancers[0].column == 3, "dance held step stops at column 3")

func _test_mistake_cap(runner: Node) -> void:
	var rules = _dealt()
	var counts: Array = []
	for ii in 3:
		_place_swapped(rules)
		counts.append(rules.mistakes)
	runner.assert_eq(counts, [1, 2, 2], "dance mistakes stop at two")

func _test_highlighted_letters(runner: Node) -> void:
	runner.assert_true(_dealt(0).highlighted_letters() == [0] and _dealt(1).highlighted_letters() == [0], "dance L0 and L1 highlight the first letter")
	runner.assert_eq(_dealt(2).highlighted_letters(), [1], "dance L2 highlights the second letter")
	var rules = _dealt(3)
	var seen: Array = [rules.highlighted_letters()]
	for ii in 2:
		_place_swapped(rules)
		seen.append(rules.highlighted_letters())
	runner.assert_eq(seen, [[], [], [0, 1]], "dance L3 highlights both letters after two mistakes")

func _test_board_letters(runner: Node) -> void:
	for level in 4:
		var rules = _dealt(level)
		var expected: Array = []
		if level < 3:
			expected = rules.dancers.map(func(dancer): return dancer.name.substr(1 if level == 2 else 0, 1))
		runner.assert_eq(Array(rules.board_letters()), expected, "dance L%d board letters" % level)
		runner.assert_eq(rules.uses_small_letters(), level >= 2, "dance L%d letter case" % level)
