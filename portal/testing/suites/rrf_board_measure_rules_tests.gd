extends RefCounted

const Delivery = RrfBoardMeasureRules.Delivery

const SEED = 8
const DEALS = 400
const NOTHING = RrfBoardMeasureRules.NOTHING
const UNITS = [90, 60, 30]
const DRAWS = [
	[[3, 1], [4, 1], [8, 2]],
	[[5, 2], [7, 2], [15, 4]],
	[[4, 2], [6, 2], [14, 4]],
]

func run(runner: Node) -> void:
	_test_project(runner)
	_test_deal(runner)
	_test_lengths(runner)
	_test_amount(runner)
	_test_blocks(runner)
	_test_stacking(runner)
	_test_boards(runner)
	_test_measuring(runner)
	_test_delivery(runner)
	_test_gone(runner)
	_test_drawing(runner)
	_test_orders(runner)
	_test_lines(runner)
	_test_building(runner)

func _table() -> Dictionary:
	return {
		"units": UNITS.duplicate(),
		"draws": DRAWS.duplicate(true),
		"first_visit": [
			{"speaker": "babs", "clip": "f0"}, {"speaker": "rabbit", "clip": "f1"},
			{"speaker": "babs", "clip": "f2"}, {"speaker": "babs", "clip": "f3"},
		],
		"greetings": ["g0", "g1", "g2", "g3", "g4"],
		"openers": ["o0", "o1", "o2", "o3", "o4", "o5"],
		"closers": ["shut0", "shut1", "shut2", "shut3", "shut4", "shut5"],
		"amounts": ["a1", "a2", "a3", "a4", "a5", "a6", "a7", "a8", "a9"],
		"half": "half",
		"unit_names": [["big_many", "big_one"], ["mid_many", "mid_one"], ["small_many", "small_one"]],
		"tips": [["t0", "t1"], ["t2", "t3"], ["t4", "t5"]],
		"help": {
			"stacked": ["s0", "s1", "s2"], "level_2": "l2", "level_3": "l3",
			"carrying": ["y0", "y1"], "empty": ["e0", "e1", "e2"],
		},
		"not_measured": ["n0", "n1", "n2"],
		"praise": ["p0", "p1", "p2"],
		"wrong": {
			"openers": ["wo0", "wo1", "wo2"], "too_long": ["wl0", "wl1", "wl2"],
			"too_short": ["ws0", "ws1", "ws2"], "ends": ["we0", "we1"],
		},
		"rabbit_line": "rabbit",
		"idle": ["i0", "i1", "i2", "i3"],
		"finished": ["d0", "d1", "d2", "d3"],
		"rabbit_finished": ["r0", "r1", "r2", "r3"],
		"finish_ends": ["x0", "x1", "x2", "x3"],
		"gestures": {
			"arrive": "arrive", "turn": "turn", "hammer": "hammer", "rabbit_out": "out",
			"rabbit_behind": ["behind", "behind", "behind", "behind_last"], "look": "look",
			"turn_back": "turn_back", "push": ["push", "push", "push", "push_last"],
		},
	}

func _random_pick(seed_value: int) -> RrfRandomPick:
	var random_pick = RrfRandomPick.new()
	random_pick.random.seed = seed_value
	return random_pick

func _rules(level: int, seed_value: int = SEED) -> RrfBoardMeasureRules:
	var rules = RrfBoardMeasureRules.create(_table(), _random_pick(seed_value))
	rules.deal(level)
	return rules

func _speeches() -> RrfBoardMeasureSpeeches:
	return RrfBoardMeasureSpeeches.create(_table(), _random_pick(SEED))

func _asked(rules: RrfBoardMeasureRules) -> int:
	for slot in rules.boards().size():
		if rules.boards()[slot].is_asked:
			return slot
	return NOTHING

func _cover(rules: RrfBoardMeasureRules, slot: int) -> void:
	rules.take_block(rules.unit())
	while rules.stack(slot):
		pass
	rules.put_block_back()

func _test_project(runner: Node) -> void:
	for rounds in 4:
		runner.assert_eq(RrfBoardMeasureRules.project_for(rounds, 7), rounds, "R1 the project of round " + str(rounds))
	for finished in 9:
		runner.assert_eq(RrfBoardMeasureRules.project_for(4, finished), finished % 4, "R1 the project after " + str(finished))

func _test_deal(runner: Node) -> void:
	var rules = _rules(1)
	var slots: Dictionary = {}
	var looks: Dictionary = {}
	var units: Dictionary = {}
	var faults = 0
	for ii in DEALS:
		rules.deal(1 + ii % 3)
		var lengths: Dictionary = {}
		var asked_count = 0
		for board in rules.boards():
			lengths[board.length] = true
			asked_count += int(board.is_asked)
			faults += int(board.blocks != 0 or board.is_gone)
		faults += int(lengths.size() != 3 or asked_count != 1)
		slots[_asked(rules)] = true
		looks[rules.look()] = true
		units[rules.unit()] = true
		faults += int(rules.unit_length() != UNITS[rules.unit()] or rules.level() != 1 + ii % 3)
	runner.assert_eq(faults, 0, "R2 three different boards, one asked")
	runner.assert_eq([slots.size(), looks.size(), units.size()], [3, 2, 3], "R2 every slot, look, and unit appears")

func _test_lengths(runner: Node) -> void:
	var rules = _rules(1)
	for level in [1, 2, 3]:
		var faults = 0
		for ii in DEALS:
			rules.deal(level)
			var unit_length = rules.unit_length()
			var step = unit_length if level == 1 else unit_length / 2
			var extra = 5 if level == 3 else 0
			var draw: Array = DRAWS[level - 1][rules.unit()]
			for board in rules.boards():
				var number = (board.length - extra) / step
				faults += int((board.length - extra) % step != 0 or number < draw[1] or number >= draw[1] + draw[0])
		runner.assert_eq(faults, 0, "R3 the lengths of level " + str(level))

func _test_amount(runner: Node) -> void:
	var rules = _rules(1)
	for level in [1, 2, 3]:
		var faults = 0
		var halves = 0
		var ones = 0
		for ii in DEALS:
			rules.deal(level)
			var length = rules.boards()[_asked(rules)].length - (5 if level == 3 else 0)
			var said = rules.whole() * rules.unit_length() + (rules.unit_length() / 2 if rules.has_half() else 0)
			faults += int(said != length or rules.whole() < 1 or rules.whole() > 9)
			faults += int(rules.is_one() != (length == rules.unit_length()))
			halves += int(rules.has_half())
			ones += int(rules.is_one())
		runner.assert_eq(faults, 0, "R4 the asked amount of level " + str(level))
		runner.assert_eq(halves > 0, level != 1, "R4 halves on level " + str(level))
		runner.assert_true(ones > 0, "R4 one unit is asked on level " + str(level))

func _test_blocks(runner: Node) -> void:
	var rules = _rules(1)
	var other = (rules.unit() + 1) % 3
	runner.assert_true(not rules.put_block_back() and not rules.take_block(other), "R5 only the asked unit")
	runner.assert_true(rules.take_block(rules.unit()) and rules.has_block(), "R5 the asked block is taken")
	runner.assert_true(not rules.take_block(rules.unit()), "R5 one block at a time")
	runner.assert_true(rules.put_block_back() and not rules.has_block(), "R5 the block goes back")
	rules.take_board(0)
	runner.assert_true(not rules.take_block(rules.unit()), "R5 no block with a board in the hand")

func _test_stacking(runner: Node) -> void:
	for level in [1, 3]:
		var rules = _rules(level)
		while level == 3 and (rules.boards()[0].length - 5) % rules.unit_length() != 0:
			rules.deal(level)
		var board = rules.boards()[0]
		runner.assert_true(not rules.stack(0) and not rules.was_stacked(), "R6 nothing is stacked without a block")
		rules.take_block(rules.unit())
		while rules.stack(0):
			pass
		var expected = (board.length - (5 if level == 3 else 0)) / rules.unit_length() + (1 if level == 3 else 0)
		runner.assert_eq(board.blocks, expected, "R6 the blocks on a board of level " + str(level))
		runner.assert_true(rules.has_block() and rules.was_stacked(), "R6 the block stays in the hand")
		runner.assert_true(not rules.can_stack(0) and rules.can_stack(1), "R6 only the covered board is full")
		rules.deal(level)
		runner.assert_true(not rules.was_stacked() and not rules.has_block(), "R6 a deal starts over")

func _test_boards(runner: Node) -> void:
	var rules = _rules(1)
	rules.take_block(rules.unit())
	rules.stack(2)
	runner.assert_true(not rules.take_board(2), "R7 no board with a block in the hand")
	rules.put_block_back()
	runner.assert_eq(rules.put_board_back(), NOTHING, "R7 no board to put back")
	runner.assert_true(rules.take_board(2) and rules.carried_board() == 2 and not rules.take_board(1), "R7 one board at a time")
	runner.assert_eq(rules.put_board_back(), 2, "R7 the board goes back to its slot")
	runner.assert_eq([rules.carried_board(), rules.boards()[2].blocks], [NOTHING, 1], "R7 the board keeps its blocks")

func _test_measuring(runner: Node) -> void:
	var rules = _rules(1)
	var board = rules.boards()[0]
	board.blocks = 1
	for case in [[5, true], [6, false], [0, true]]:
		board.length = rules.unit_length() + case[0]
		runner.assert_eq(rules.is_measured(0), case[1], "R8 measured with " + str(case[0]) + " missing")
	runner.assert_true(rules.is_covered(0), "R8 covered at the full length")
	board.length = rules.unit_length() + 5
	runner.assert_true(not rules.is_covered(0), "R8 not covered short of the length")

func _test_delivery(runner: Node) -> void:
	var rules = _rules(1)
	runner.assert_eq(rules.deliver(), Delivery.NOT_CARRIED, "R9 nothing to deliver")
	var asked = _asked(rules)
	rules.take_board(asked)
	runner.assert_eq([rules.deliver(), rules.carried_board()], [Delivery.NOT_MEASURED, asked], "R9 not measured stays carried")
	rules.put_board_back()
	_cover(rules, asked)
	rules.take_board(asked)
	runner.assert_eq([rules.deliver(), rules.carried_board(), rules.delivered()], [Delivery.RIGHT, NOTHING, asked], "R9 the right board")
	runner.assert_true(not rules.is_too_long(), "R9 the right board is not too long")
	var sides: Dictionary = {}
	for ii in DEALS:
		rules.deal(1)
		var other = (_asked(rules) + 1) % 3
		_cover(rules, other)
		rules.take_board(other)
		var is_longer = rules.boards()[other].length > rules.boards()[_asked(rules)].length
		if rules.deliver() != Delivery.WRONG or rules.carried_board() != NOTHING or rules.is_too_long() != is_longer:
			sides["fault"] = true
		sides[is_longer] = true
	runner.assert_eq(sides.size(), 2, "R9 wrong boards, too long and too short")

func _test_gone(runner: Node) -> void:
	var rules = _rules(1)
	var asked = _asked(rules)
	for slot in 3:
		if slot == asked:
			continue
		_cover(rules, slot)
		rules.take_board(slot)
		rules.deliver()
		rules.remove_delivered()
		runner.assert_true(rules.boards()[slot].is_gone and not rules.take_board(slot), "R10 a gone board is not taken")
		rules.boards()[slot].blocks = 0
		rules.take_block(rules.unit())
		runner.assert_true(not rules.can_stack(slot) and not rules.stack(slot), "R10 a gone board takes no blocks")
		rules.put_block_back()
	var left = rules.boards().filter(func(board): return not board.is_gone)
	runner.assert_true(left.size() == 1 and left[0].is_asked, "R10 the asked board is left")

func _test_drawing(runner: Node) -> void:
	for case in [[60, 0, false], [65, 0, true], [75, 1, false], [95, 2, true], [260, 13, true], [270, 14, false]]:
		var length: int = case[0]
		var middles = RrfBoardMeasureRules.middle_count(length)
		var long_end = RrfBoardMeasureRules.has_long_end(length)
		runner.assert_eq([middles, long_end], [case[1], case[2]], "R11 the cels of " + str(length))
		runner.assert_eq(30 + 15 * middles + (35 if long_end else 30), length, "R11 the cels fill " + str(length))

func _test_orders(runner: Node) -> void:
	var speeches = _speeches()
	var first = speeches.greeting(true)
	runner.assert_eq(first.map(func(entry): return [entry["speaker"], entry.get("clip", entry.get("gesture"))]),
		[["babs", "arrive"], ["babs", "f0"], ["rabbit", "f1"], ["babs", "f2"], ["babs", "f3"]], "R12 the first greeting")
	var later = speeches.greeting(false)
	runner.assert_true(later.size() == 2 and later[0]["gesture"] == "arrive" and later[1]["clip"].begins_with("g"), "R12 a later greeting")
	for level in [1, 2, 3]:
		var pairs: Dictionary = {}
		var faults = 0
		for ii in 60:
			var clips = speeches.order(level, 1, 4, false, false).map(func(entry): return entry["clip"])
			var pair = clips[0].substr(1)
			pairs[int(pair)] = true
			faults += int(clips != ["o" + pair, "a4", "mid_many", "shut" + pair])
		var found = pairs.keys()
		found.sort()
		runner.assert_eq(faults, 0, "R12 one pair around the amount on level " + str(level))
		runner.assert_eq(found, [4, 5] if level == 3 else [0, 1, 2, 3], "R12 the pairs of level " + str(level))
	var half = speeches.order(2, 2, 1, true, false).map(func(entry): return entry["clip"])
	runner.assert_eq(half.slice(1, 4), ["a1", "half", "small_many"], "R12 a half is said")
	var one = speeches.order(1, 0, 1, false, true).map(func(entry): return entry["clip"])
	runner.assert_eq(one.slice(1, 3), ["a1", "big_one"], "R12 one unit is singular")

func _clips(speech: Array[Dictionary]) -> Array:
	return speech.map(func(entry): return entry.get("clip", ""))

func _test_lines(runner: Node) -> void:
	var speeches = _speeches()
	runner.assert_eq(_clips(speeches.help(1, true, true)), ["s0", "s1", "s2"], "R13 help after stacking")
	runner.assert_eq(_clips(speeches.help(2, true, false)), ["s0", "s1", "s2", "l2"], "R13 help on level 2")
	runner.assert_eq(_clips(speeches.help(3, true, false)), ["s0", "s1", "s2", "l3"], "R13 help on level 3")
	runner.assert_eq(_clips(speeches.help(3, false, true)), ["y0", "y1"], "R13 help with a block")
	runner.assert_eq(_clips(speeches.help(2, false, false)), ["e0", "e1", "e2"], "R13 help with empty hands")
	runner.assert_eq(_clips(speeches.tip(2)), ["t4", "t5"], "R13 a tip")
	runner.assert_eq(_clips(speeches.block_name(1)), ["mid_one"], "R13 a block name")
	runner.assert_true(speeches.not_measured()[0]["clip"].begins_with("n"), "R13 not measured")
	runner.assert_eq(speeches.rabbit_line(), [{"speaker": "rabbit", "clip": "rabbit"}] as Array[Dictionary], "R13 the rabbit")
	runner.assert_true(speeches.idle()[0]["clip"].begins_with("i"), "R13 idle")
	runner.assert_true(speeches.praise()[0]["clip"].begins_with("p"), "R13 praise")
	for too_long in [true, false]:
		var speech = speeches.wrong(too_long)
		var clips = _clips(speech)
		runner.assert_true(speech.size() == 4 and speech[2] == {"step": "gone"}, "R13 the board is gone third")
		runner.assert_true(clips[0].begins_with("wo") and clips[1].begins_with("wl" if too_long else "ws") and clips[3].begins_with("we"), "R13 the wrong lines " + str(clips))

func _test_building(runner: Node) -> void:
	var speeches = _speeches()
	var names = func(entry): return entry.get("clip", entry.get("gesture", entry.get("step")))
	var build = ["turn", "hammer", "work", "cloud_close", "change", "cloud_open"]
	runner.assert_eq(speeches.build().map(names), build, "R14 the build")
	for case in [[0, "behind"], [3, "behind_last"]]:
		var project: int = case[0]
		var done = speeches.project_done(project)
		var listed = done.map(names)
		var expected = ["out", "behind", case[1], "look", "d%d" % project, "turn_back", "r%d" % project, "push", "arrive"]
		runner.assert_eq(listed.slice(0, 9), expected, "R14 project done " + str(project))
		runner.assert_true(listed[9].begins_with("x"), "R14 the last line")
		runner.assert_eq(listed.slice(10), build, "R14 the second build")
		var speakers = done.slice(0, 10).map(func(entry): return entry.get("speaker", ""))
		runner.assert_eq(speakers, ["rabbit", "", "rabbit", "babs", "babs", "babs", "rabbit", "", "rabbit", "babs"], "R14 who plays")
