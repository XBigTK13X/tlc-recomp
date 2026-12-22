extends RefCounted

const Check = RrkNumberLumberRules.Check
const Reward = RrkNumberLumberRules.Reward
const Kind = RrkNumberLumberBoard.Kind

const SEED = 5050
const ROUNDS = 200
const CELLS = [24, 24, 33, 33]
const CARRY_LENGTH = 51

func run(runner: Node) -> void:
	_test_level(runner)
	_test_cells(runner)
	_test_layout_order(runner)
	_test_kinds(runner)
	_test_buttons(runner)
	_test_finish(runner)
	_test_passing(runner)
	_test_targets(runner)
	_test_chain(runner)
	_test_grass_target(runner)
	_test_reward_step(runner)
	_test_level_line(runner)
	_test_carry_offset(runner)

func _layout(logs: Array, turtles: Array, grass: Array) -> Dictionary:
	var as_floats = func(cell): return float(cell)
	return {"logs": logs.map(as_floats), "turtles": turtles.map(as_floats), "grass": grass.map(as_floats)}

func _tables() -> Dictionary:
	var layouts = [
		[_layout([2], [], []), _layout([3], [], []), _layout([4], [], [])],
		[_layout([5], [10], []), _layout([6], [11], [])],
		[_layout([2], [10], [4, 12, 20]), _layout([3], [11], [5, 13, 21]), _layout([4], [12], [6, 14, 22]), _layout([5], [13], [7, 15, 23])],
		[_layout([2, 14], [27], [19, 28, 30, 32])],
	]
	var levels: Array = []
	for ii in layouts.size():
		levels.append({"cells": float(CELLS[ii]), "layouts": layouts[ii]})
	var carry_dx: Array = []
	for ii in CARRY_LENGTH:
		carry_dx.append(float(ii - 20))
	return {"levels": levels, "carry_dx": carry_dx}

func _rules() -> RrkNumberLumberRules:
	var random = RandomNumberGenerator.new()
	random.seed = SEED
	return RrkNumberLumberRules.new(random, _tables())

func _test_level(runner: Node) -> void:
	var levels = [0, 2, 3, 6, 9, 11, 12].map(func(counter): return RrkNumberLumberRules.level_for(counter))
	runner.assert_true(levels == [1, 1, 2, 3, 4, 4, 4], "R1 level follows the counter and caps at 4")

func _test_cells(runner: Node) -> void:
	var points = [1, 7, 9, 15, 17, 24, 26, 33].map(func(cell): return RrkNumberLumberRules.cell_point(cell))
	var expected = [Vector2i(150, 282), Vector2i(606, 282), Vector2i(521, 196), Vector2i(161, 196), Vector2i(170, 132), Vector2i(506, 132), Vector2i(457, 87), Vector2i(176, 87)]
	runner.assert_true(points == expected, "R2 cell points at each row end")
	var rows = [1, 7, 9, 15, 17, 24, 26, 33].map(func(cell): return RrkNumberLumberRules.row_of(cell))
	runner.assert_true(rows == [1, 1, 2, 2, 3, 3, 4, 4], "R2 rows by cell")
	var corners = [8, 16, 25]
	var bare = corners.all(func(cell): return RrkNumberLumberRules.cell_point(cell) == Vector2i.ZERO)
	runner.assert_true(bare and corners.map(func(cell): return RrkNumberLumberRules.row_of(cell)) == [1, 2, 3], "R2 corner cells have no point and belong to the row they end")

func _test_layout_order(runner: Node) -> void:
	var rules = _rules()
	var taken: Array = []
	for ii in 4:
		taken.append(rules.deal(1).log_cells[0])
	runner.assert_true(taken == [2, 3, 4, 2], "R3 deal takes rows in order from 0 and wraps")
	rules.deal(1)
	var changed = [rules.deal(2).log_cells[0], rules.deal(2).log_cells[0]]
	runner.assert_true(changed == [5, 6], "R3 the index is taken modulo the row count after a level change")

func _test_kinds(runner: Node) -> void:
	var board = _rules().deal(3)
	var kinds = [2, 10, 4, 12, 20].map(func(cell): return board.kind_of(cell))
	var rest = range(1, 34).filter(func(cell): return not [2, 10, 4, 12, 20].has(cell))
	var rocks = rest.all(func(cell): return board.kind_of(cell) == Kind.ROCK)
	runner.assert_true(kinds == [Kind.LOG, Kind.TURTLE, Kind.GRASS, Kind.GRASS, Kind.GRASS] and rocks and board.cells == 33 and board.level == 3, "R4 kinds by cell, unlisted cells are rock")

func _test_buttons(runner: Node) -> void:
	var rules = _rules()
	var fixed = rules.buttons(1) == [1, 2, 3, 4] and rules.buttons(2) == [1, 2, 3, 4, 5, 6]
	runner.assert_true(fixed and rules.deal(2).buttons == [1, 2, 3, 4, 5, 6], "R5 levels 1 and 2 have fixed buttons")
	for level in [3, 4]:
		var seen: Array = []
		for ii in ROUNDS:
			var counts = rules.buttons(level)
			if not seen.has(counts):
				seen.append(counts)
		var shapes = seen.all(func(counts): return counts[0] == 1 and counts[1] in [2, 3] and counts[-1] in [5, 6] and counts.size() == (4 if level == 3 else 3) and (level == 4 or counts[2] == 4))
		runner.assert_true(shapes and seen.size() == 4, "R5 level %d produces both choices of each pair" % level)

func _test_finish(runner: Node) -> void:
	var rules = _rules()
	var held = true
	for level in [1, 2, 3, 4]:
		var board = rules.deal(level)
		var finish = 23 if level < 3 else 32
		held = held and RrkNumberLumberRules.finish_position(level) == finish
		held = held and rules.check(board, finish, 0) == Check.FINISH and rules.check(board, finish, 3) == Check.FINISH and rules.check(board, finish + 1, 2) == Check.FINISH
		held = held and rules.check(board, finish - 1, 2) == Check.JUMP and not RrkNumberLumberRules.is_finished(finish - 1, level)
	runner.assert_true(held, "R6 the crossing ends at 23 or 32, even with jumps left")

func _test_passing(runner: Node) -> void:
	var rules = _rules()
	var board = rules.deal(3)
	var passed = [1, 9, 3].all(func(position): return rules.check(board, position, 1) == Check.JUMP)
	var landed = [1, 9, 3, 7].map(func(position): return rules.check(board, position, 0))
	runner.assert_true(passed and landed == [Check.LOG, Check.TURTLE, Check.GRASS, Check.REST], "R7 cells passed over have no effect")

func _test_targets(runner: Node) -> void:
	var log_targets = {}
	var turtle_targets = {}
	for position in range(1, 6):
		log_targets[position] = 14 - position
	for position in range(8, 13):
		log_targets[position] = 30 - position
	for position in range(17, 22):
		log_targets[position] = 48 - position
	for position in range(9, 14):
		turtle_targets[position] = 14 - position
	for position in range(17, 23):
		turtle_targets[position] = 30 - position
	for position in range(26, 32):
		turtle_targets[position] = 48 - position
	var logs_hold = range(0, 33).all(func(position): return RrkNumberLumberRules.log_target(position) == log_targets.get(position, -1))
	var turtles_hold = range(0, 33).all(func(position): return RrkNumberLumberRules.turtle_target(position) == turtle_targets.get(position, -1))
	runner.assert_true(logs_hold, "R8 log targets for every position range, -1 elsewhere")
	runner.assert_true(turtles_hold, "R8 turtle targets for every position range, -1 elsewhere")

func _test_chain(runner: Node) -> void:
	var rules = _rules()
	var board = rules.deal(4)
	var first = rules.check(board, 1, 0)
	var second = rules.check(board, RrkNumberLumberRules.log_target(1), 0)
	runner.assert_true(first == Check.LOG and second == Check.LOG, "R9 a log onto a log checks as a log again")

func _test_grass_target(runner: Node) -> void:
	var rules = _rules()
	var board = rules.deal(4)
	var seen: Array = []
	for ii in ROUNDS:
		var target = rules.grass_target(board, 18)
		if not seen.has(target):
			seen.append(target)
	seen.sort()
	runner.assert_true(seen == [27, 29, 31], "R10 the grass target is another grass, never itself")

func _test_reward_step(runner: Node) -> void:
	var rules = _rules()
	var steps: Array = []
	for ii in 4:
		steps.append(rules.reward_step(0, false))
	runner.assert_true(steps == [Reward.NONE, Reward.SUPPLY, Reward.NONE, Reward.SUPPLY], "R11 every second crossing gives a supply")
	var held: Array = []
	for ii in 2:
		held.append(rules.reward_step(0, true))
		held.append(rules.reward_step(12, false))
	runner.assert_true(held.all(func(step): return step == Reward.NONE), "R11 practice and counter 12 give none")

func _test_level_line(runner: Node) -> void:
	var lines = [0, 1, 3, 5, 6, 9, 12].map(func(counter): return RrkNumberLumberRules.level_line(counter))
	runner.assert_true(lines == [1, 0, 2, 0, 3, 0, 0], "R12 level line at counters 0, 3, and 6 only")

func _test_carry_offset(runner: Node) -> void:
	var rules = _rules()
	var turtle = [9, 26].map(func(position): return rules.carry_offset(Check.TURTLE, position))
	var log_ride = [1, 17].map(func(position): return rules.carry_offset(Check.LOG, position))
	runner.assert_true(turtle == [-11, 6] and log_ride == [29, 13], "R13 turtles read dx by position, logs from the far end")
	runner.assert_true(rules.carry_offset(Check.GRASS, 9) == 0, "R13 other checks have no carry offset")
