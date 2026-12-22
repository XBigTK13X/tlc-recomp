extends RefCounted

const Target = RrkDinerLineupDrop.Target
const Kind = RrkDinerLineupRules.Kind
const Reward = RrkDinerLineupRules.Reward

const SEED = 4141
const ROUNDS = 600
const SLOT_X = [[100, 200, 300], [100, 200, 300, 400], [100, 200, 300, 400], [100, 180, 260, 340, 420]]
const SIGN_PAIRS = {"height": [0, 1], "length": [2, 3], "size": [4, 5], "volume": [6, 7], "count": [8, 9]}
const SET_COUNT = 3
const EDGE_FRAMES = [90, 91, 92, 93, 94]

func run(runner: Node) -> void:
	_test_level(runner)
	_test_draws(runner)
	_test_answer(runner)
	_test_counter_order(runner)
	_test_height_edge(runner)
	_test_count_rows(runner)
	_test_drop(runner)
	_test_judge(runner)
	_test_reward_step(runner)
	_test_hint_number(runner)

func _tables(edge_frames: Array = EDGE_FRAMES) -> Dictionary:
	var levels: Array = []
	for level_index in SLOT_X.size():
		var width: int = SLOT_X[level_index].size()
		var sheets = {}
		var sets = {}
		for kind in RrkDinerLineupRules.KIND_NAMES.size():
			var kind_name: String = RrkDinerLineupRules.KIND_NAMES[kind]
			sheets[kind_name] = float(1000 + level_index * 10 + kind)
			var rows: Array = []
			for set_index in SET_COUNT:
				rows.append(range(set_index * 10, set_index * 10 + width).map(func(frame): return float(frame)))
			sets[kind_name] = rows
		var fruit_lists: Array = []
		var fruit_count = 0 if level_index < 2 else (1 if level_index == 2 else 4)
		for fruit in fruit_count:
			var lists: Array = []
			for slot in width:
				lists.append([float(fruit * 100 + slot * 10), float(fruit * 100 + slot * 10 + 1)])
			fruit_lists.append(lists)
		levels.append({"slot_x": SLOT_X[level_index], "sheets": sheets, "sets": sets, "fruit_lists": fruit_lists})
	return {"levels": levels, "sign_pairs": SIGN_PAIRS, "height_edge_frames": edge_frames}

func _rules(tables: Dictionary = _tables()) -> RrkDinerLineupRules:
	var random = RandomNumberGenerator.new()
	random.seed = SEED
	return RrkDinerLineupRules.new(random, tables)

func _rounds(level: int, rules: RrkDinerLineupRules = _rules()) -> Array:
	var rounds: Array = []
	for ii in ROUNDS:
		rounds.append(rules.deal(level))
	return rounds

func _sorted(values: Array) -> Array:
	var copy = values.duplicate()
	copy.sort()
	return copy

func _unique(values: Array) -> Array:
	var found: Array = []
	for value in values:
		if not found.has(value):
			found.append(value)
	return _sorted(found)

func _repeats(rounds: Array, read: Callable) -> Array:
	var repeated: Array = []
	for ii in range(1, rounds.size()):
		if read.call(rounds[ii]) == read.call(rounds[ii - 1]):
			repeated.append(read.call(rounds[ii]))
	return _unique(repeated)

func _test_level(runner: Node) -> void:
	var levels = [0, 2, 3, 6, 9, 11, 12].map(func(counter): return RrkDinerLineupRules.level_for(counter))
	var widths = [1, 2, 3, 4].map(func(level): return _rules().deal(level).answer.size())
	runner.assert_true(levels == [1, 1, 2, 3, 4, 4, 4] and widths == [3, 4, 4, 5], "R1 level follows the counter and sets the slot count")

func _test_draws(runner: Node) -> void:
	var kinds_hold = true
	for level in [1, 2, 3, 4]:
		var rounds = _rounds(level)
		var expected = [Kind.HEIGHT, Kind.LENGTH, Kind.SIZE] if level < 3 else [Kind.HEIGHT, Kind.VOLUME, Kind.COUNT]
		kinds_hold = kinds_hold and _unique(rounds.map(func(dealt): return dealt.kind)) == expected
		var repeated = _repeats(rounds, func(dealt): return dealt.kind)
		kinds_hold = kinds_hold and repeated == ([] if level < 3 else [Kind.VOLUME, Kind.COUNT])
		kinds_hold = kinds_hold and rounds.all(func(dealt): return dealt.sheet_index == 1000 + (level - 1) * 10 + dealt.kind)
	runner.assert_true(kinds_hold, "R2 kinds follow the level, and only the late volume and count kinds can repeat")
	var rounds = _rounds(2)
	var free = true
	for read in [func(dealt): return dealt.gopher_exit, func(dealt): return dealt.voice, func(dealt): return dealt.fruit_list]:
		free = free and _repeats(rounds, read).is_empty()
	free = free and _unique(rounds.map(func(dealt): return dealt.voice)) == [0, 1, 2]
	free = free and _unique(rounds.map(func(dealt): return dealt.gopher_exit)) == [0, 1, 2]
	free = free and _unique(rounds.map(func(dealt): return dealt.fruit_list)) == [0, 1, 2, 3]
	runner.assert_true(free, "R2 exit, voice, and fruit list never repeat")
	runner.assert_true(_repeats(rounds, func(dealt): return _sorted(dealt.answer)).is_empty(), "R2 the table set never repeats, across kinds")

func _test_answer(runner: Node) -> void:
	var rows_hold = true
	var directions: Array = []
	for dealt in _rounds(2):
		var row = _sorted(dealt.answer)
		var flipped = dealt.answer != row
		var pair: Array = SIGN_PAIRS[RrkDinerLineupRules.KIND_NAMES[dealt.kind]]
		rows_hold = rows_hold and (not flipped or dealt.answer == [row[3], row[2], row[1], row[0]])
		rows_hold = rows_hold and [dealt.left_sign, dealt.right_sign] == ([pair[1], pair[0]] if flipped else pair)
		directions.append(flipped)
	runner.assert_true(rows_hold and directions.has(true) and directions.has(false), "R3 a flipped round reverses the row and swaps the signs")

func _test_counter_order(runner: Node) -> void:
	var holds = true
	for dealt in _rounds(4):
		holds = holds and _sorted(dealt.counter_order) == _sorted(dealt.answer)
		holds = holds and _rules().wrong_slots(dealt.counter_order, dealt.answer).size() == 2
	runner.assert_true(holds, "R4 the counter order is the answer with two slots swapped")

func _test_height_edge(runner: Node) -> void:
	var edges = [0, 10, 20]
	var tables = _tables(edges)
	for level_table in tables["levels"]:
		level_table["sets"]["height"] = [level_table["sets"]["height"][0]]
		level_table["sets"]["length"] = [level_table["sets"]["length"][1]]
		level_table["sets"]["size"] = [level_table["sets"]["size"][2]]
	var checked = 0
	var held = true
	for dealt in _rounds(2, _rules(tables)):
		if dealt.kind != Kind.HEIGHT:
			continue
		checked += 1
		held = held and dealt.counter_order[0] != 0 and dealt.counter_order[3] != 0
	runner.assert_true(held and checked > 0, "R4 a height edge frame is moved off both ends of the counter")

func _test_count_rows(runner: Node) -> void:
	var holds = true
	var counted = 0
	for level in [3, 4]:
		for dealt in _rounds(level):
			if dealt.kind != Kind.COUNT:
				continue
			counted += 1
			var row = _sorted(dealt.answer)
			var fruit = 0 if level == 3 else dealt.fruit_list
			for slot in row.size():
				holds = holds and (row[slot] - fruit * 100 - slot * 10) in [0, 1]
	runner.assert_true(holds and counted > 0, "R5 count rounds take each slot from its own list")

func _test_drop(runner: Node) -> void:
	var rules = _rules()
	var open = {Target.SHELF: [false, false, false], Target.COUNTER: [false, false, false]}
	var full = {Target.SHELF: [true, false, false], Target.COUNTER: [false, true, false]}
	var size = Vector2i(40, 50)
	var drop_at = func(center: int, bottom: int, slots: Dictionary) -> Array:
		var result = rules.drop(Vector2i(center - 20, bottom - 50), size, slots)
		return [result.target, result.slot]
	var before = drop_at.call(100, 122, open)
	rules.deal(1)
	var missed = [Target.RETURN, -1]
	runner.assert_true(before == missed and drop_at.call(100, 122, open) == [Target.SHELF, 0], "R6 a drop needs a dealt round and lands on the shelf")
	runner.assert_true(drop_at.call(300, 266, open) == [Target.COUNTER, 2], "R6 a drop lands on the lower counter")
	runner.assert_true(drop_at.call(100, 122, full) == missed and drop_at.call(200, 266, full) == missed, "R6 a full slot sends the item back")
	runner.assert_true(drop_at.call(200, 390, open) == missed and drop_at.call(500, 122, open) == missed, "R6 a drop out of range returns")
	var inside = drop_at.call(147, 151, open) == [Target.SHELF, 0] and drop_at.call(100, 93, open) == [Target.SHELF, 0]
	var outside = drop_at.call(148, 122, open) == missed and drop_at.call(100, 152, open) == missed and drop_at.call(100, 92, open) == missed
	runner.assert_true(inside and outside, "R6 the half width and 30 pixel limits are exclusive")

func _test_judge(runner: Node) -> void:
	var rules = _rules()
	var answer = [1, 2, 3, 4]
	var cases = [[answer, 0], [[1, 2, 4, 3], 2], [[2, 1, 3, 4], 3], [[1, 3, 2, 4], 4], [[4, 2, 3, 1], 4], [[2, 3, 1, 4], 3], [[2, 3, 4, 1], 1]]
	var codes = cases.all(func(row): return rules.judge(row[0], answer, 2) == row[1])
	runner.assert_true(codes and rules.judge([1, 3, 2, 4], answer, 1) == 1 and rules.judge([3, 2, 1], [1, 2, 3], 1) == 1, "R7 judge codes, and level 1 never gives 4")
	runner.assert_true(rules.wrong_slots([1, 3, 2, 4], answer) == [1, 2] and rules.wrong_slots(answer, answer).is_empty(), "R7 wrong slots")

func _test_reward_step(runner: Node) -> void:
	var rules = _rules()
	var steps: Array = []
	for ii in 4:
		steps.append(rules.reward_step(0, false))
	runner.assert_true(steps == [Reward.NONE, Reward.REWARD, Reward.NONE, Reward.REWARD], "R8 the first correct round gives no reward, then they alternate")
	var held = [rules.reward_step(0, true), rules.reward_step(0, true), rules.reward_step(12, false), rules.reward_step(12, false)]
	runner.assert_true(held.all(func(step): return step == Reward.NONE) and rules.reward_step(3, false) == Reward.REWARD, "R8 practice and a full counter give none")

func _test_hint_number(runner: Node) -> void:
	var cases = [
		[Kind.HEIGHT, 1, 0, 2], [Kind.LENGTH, 2, 0, 1], [Kind.SIZE, 1, 0, 3], [Kind.VOLUME, 3, 0, 5], [Kind.VOLUME, 4, 0, 7],
		[Kind.COUNT, 3, 2, 4], [Kind.COUNT, 4, 0, 0], [Kind.COUNT, 4, 1, 6], [Kind.COUNT, 4, 2, 9], [Kind.COUNT, 4, 3, 8],
	]
	var rules = _rules()
	var holds = true
	for row in cases:
		var dealt = RrkDinerLineupRound.new()
		dealt.kind = row[0]
		dealt.level = row[1]
		dealt.fruit_list = row[2]
		holds = holds and rules.hint_number(dealt) == row[3]
	runner.assert_true(holds, "R9 hint number per kind, level, and fruit list")
