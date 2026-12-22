extends RefCounted

const SEED = 4040
const DEALS = 2000
const Outcome = RrkGetYourBearingsRules.Outcome

func run(runner: Node) -> void:
	_test_level_and_size(runner)
	_test_points(runner)
	_test_hiding(runner)
	_test_clue_list(runner)
	_test_poses(runner)
	_test_highlights(runner)
	_test_wrong_cell(runner)
	_test_landmark_click(runner)
	_test_direction_narrowing(runner)
	_test_close_and_far(runner)
	_test_no_narrowing(runner)
	_test_demo(runner)
	_test_pictures(runner)

func _tables() -> Dictionary:
	var levels: Array = []
	for level in range(1, 5):
		var size = RrkGetYourBearingsRules.grid_size(level)
		var cells: Array = []
		for index in range(size * size):
			cells.append([[index, 0], [index + 100, 1], [index + 200, 2]])
		levels.append({"cells": cells})
	return {"levels": levels, "clue_kinds": [[0, "b"], [11.0, "u"], [2, "c"]]}

func _rules() -> RrkGetYourBearingsRules:
	var random = RandomNumberGenerator.new()
	random.seed = SEED
	return RrkGetYourBearingsRules.new(random, _tables())

func _round(level: int, kind: int, letter: String, hiding: Vector2i = Vector2i(5, 5)) -> RrkGetYourBearingsRound:
	var round = RrkGetYourBearingsRound.new()
	round.level = level
	round.hiding = hiding
	round.clues.assign([RrkGetYourBearingsClue.new(1, kind, letter), RrkGetYourBearingsClue.new(2, 0, "b")])
	return round

func _second_miss(level: int, kind: int, letter: String, cell: Vector2i) -> RrkGetYourBearingsAnswer:
	var round = _round(level, kind, letter)
	round.misses = 1
	return _rules().click(round, cell)

func _row(row: int, size: int) -> Array:
	var cells: Array = []
	for column in range(1, size + 1):
		cells.append(Vector2i(column, row))
	return cells

func _column(column: int, size: int) -> Array:
	var cells: Array = []
	for row in range(1, size + 1):
		cells.append(Vector2i(column, row))
	return cells

func _sorted(cells: Array) -> Array:
	var copy = cells.duplicate()
	copy.sort()
	return copy

func _same(runner: Node, actual: Array, expected: Array, label: String) -> void:
	runner.assert_true(_sorted(actual) == _sorted(expected), "%s: %s" % [label, actual])

func _test_level_and_size(runner: Node) -> void:
	var levels: Array = []
	for counter in range(13):
		levels.append(RrkGetYourBearingsRules.level_for(counter))
	runner.assert_true(levels == [1, 1, 1, 2, 2, 2, 3, 3, 3, 4, 4, 4, 4], "R1 level from counter")
	for level in range(1, 5):
		runner.assert_true(RrkGetYourBearingsRules.grid_size(level) == (5 if level < 3 else 6), "R1 grid size %d" % level)

func _test_points(runner: Node) -> void:
	var expected = [
		[1, Vector2i(1, 1), Vector2i(165, 55), Vector2i(168, 57)],
		[1, Vector2i(5, 5), Vector2i(385, 255), Vector2i(388, 257)],
		[3, Vector2i(1, 1), Vector2i(140, 53), Vector2i(143, 55)],
		[3, Vector2i(6, 6), Vector2i(415, 293), Vector2i(418, 295)],
	]
	for entry in expected:
		runner.assert_true(RrkGetYourBearingsRules.tile_point(entry[0], entry[1]) == entry[2], "R2 tile point %s" % [entry])
		runner.assert_true(RrkGetYourBearingsRules.clock_point(entry[0], entry[1]) == entry[3], "R2 clock point %s" % [entry])

func _test_hiding(runner: Node) -> void:
	var excluded = {
		1: [Vector2i(2, 2), Vector2i(4, 2), Vector2i(2, 4), Vector2i(4, 4), Vector2i(3, 3)],
		2: [Vector2i(2, 3), Vector2i(4, 3), Vector2i(3, 3)],
		3: [],
	}
	var rules = _rules()
	for level in excluded:
		var seen: Dictionary = {}
		for deal_number in range(DEALS):
			seen[rules.deal(level).hiding] = true
		var size = RrkGetYourBearingsRules.grid_size(level)
		runner.assert_true(seen.size() == size * size - excluded[level].size(), "R3 every allowed cell at level %d" % level)
		for cell in excluded[level]:
			runner.assert_true(not seen.has(cell), "R3 level %d never hides at %s" % [level, cell])

func _test_clue_list(runner: Node) -> void:
	var rules = _rules()
	var round = rules.deal(3)
	var index = (round.hiding.y - 1) * 6 + round.hiding.x - 1
	var sounds: Array = []
	for step in range(4):
		sounds.append(rules.current_clue(round).sound)
		rules.advance_clue(round)
	runner.assert_true(sounds == [index, index + 100, index + 200, index], "R4 record order and wrap")
	runner.assert_true(round.clues[1].kind == 11 and round.clues[1].letter == "u", "R4 kind and letter from clue table")
	runner.assert_true(round.level == 3 and round.misses == 0 and round.dead.is_empty() and round.clue_index == 1, "R4 round state")

func _test_poses(runner: Node) -> void:
	var expected = {"u": "Up", "d": "Down", "l": "Left", "r": "Right", "c": "None", "b": "None", "n": "None"}
	for letter in expected:
		runner.assert_true(RrkGetYourBearingsRules.pose_for(1, letter) == expected[letter], "R5 pose %s" % letter)
		runner.assert_true(RrkGetYourBearingsRules.pose_for(4, letter) == "None", "R5 level 4 pose %s" % letter)

func _test_highlights(runner: Node) -> void:
	_same(runner, RrkGetYourBearingsRules.highlight_cells(1, 0), [], "R6 kind 0")
	var first_level = [Vector2i(2, 2), Vector2i(4, 2), Vector2i(2, 4), Vector2i(4, 4)]
	var second_level = [Vector2i(2, 3), Vector2i(4, 3), Vector2i(2, 4), Vector2i(4, 4)]
	for number in range(1, 5):
		_same(runner, RrkGetYourBearingsRules.highlight_cells(1, number), [first_level[number - 1]], "R6 level 1 landmark %d" % number)
		_same(runner, RrkGetYourBearingsRules.highlight_cells(2, number), [second_level[number - 1]], "R6 level 2 landmark %d" % number)
	_same(runner, RrkGetYourBearingsRules.highlight_cells(3, 11), _row(1, 6), "R6 row")
	_same(runner, RrkGetYourBearingsRules.highlight_cells(3, 21), _column(1, 6), "R6 column")
	_same(runner, RrkGetYourBearingsRules.highlight_cells(3, 31), _row(1, 6) + _row(3, 6), "R6 row pair")
	_same(runner, RrkGetYourBearingsRules.highlight_cells(4, 41), _column(1, 6) + _column(3, 6), "R6 column pair")
	runner.assert_true(RrkGetYourBearingsRules.landmarks(1).size() == 4 and RrkGetYourBearingsRules.landmarks(2).size() == 2, "R6 drawn landmarks")
	runner.assert_true(RrkGetYourBearingsRules.landmarks(3).is_empty(), "R6 no landmarks at level 3")

func _test_wrong_cell(runner: Node) -> void:
	var rules = _rules()
	var round = _round(3, 0, "b")
	var answer = rules.click(round, Vector2i(6, 6))
	runner.assert_true(answer.outcome == Outcome.NEXT_CLUE and round.clue_index == 1, "R7 next clue")
	runner.assert_true(round.dead == [Vector2i(6, 6)] and round.misses == 1, "R7 cell dead")
	answer = rules.click(round, Vector2i(6, 6))
	runner.assert_true(answer.outcome == Outcome.IGNORED and round.misses == 1 and round.clue_index == 1, "R7 dead cell ignored")
	runner.assert_true(rules.click(round, Vector2i(7, 1)).outcome == Outcome.IGNORED, "R7 off grid ignored")
	runner.assert_true(rules.click(round, round.hiding).outcome == Outcome.FOUND, "R7 hiding place found")

func _test_landmark_click(runner: Node) -> void:
	var expected = {1: ["10", "10"], 2: ["11", "12"], 3: ["12", "11"], 4: ["13", "13"]}
	for number in expected:
		var cell: Vector2i = RrkGetYourBearingsRules.landmarks(1)[number]
		for misses in range(2):
			var round = _round(1, 0, "b")
			round.misses = misses
			var answer = _rules().click(round, cell)
			runner.assert_true(answer.outcome == Outcome.LANDMARK and answer.landmark == number, "R8 landmark %d" % number)
			runner.assert_true(answer.sound_suffix == expected[number][misses], "R8 suffix %d after %d misses" % [number, misses])
			_same(runner, answer.cells, [cell], "R8 highlight %d" % number)
			runner.assert_true(round.misses == misses and round.clue_index == 0 and round.dead.is_empty(), "R8 state unchanged %d" % number)

func _test_direction_narrowing(runner: Node) -> void:
	var cases = [
		["u", Vector2i(1, 3), Vector2i(3, 1), _row(1, 5)],
		["d", Vector2i(1, 1), Vector2i(3, 5), _row(3, 5) + _row(4, 5) + _row(5, 5)],
		["l", Vector2i(5, 1), Vector2i(1, 5), _column(1, 5)],
		["r", Vector2i(1, 5), Vector2i(5, 1), _column(3, 5) + _column(4, 5) + _column(5, 5)],
	]
	for entry in cases:
		var answer = _second_miss(1, 1, entry[0], entry[1])
		runner.assert_true(answer.outcome == Outcome.NARROW, "R9 narrows %s" % entry[0])
		_same(runner, answer.cells, entry[3], "R9 cells %s" % entry[0])
		runner.assert_true(_second_miss(1, 1, entry[0], entry[2]).outcome == Outcome.NEXT_CLUE, "R9 right side %s" % entry[0])
	var rules = _rules()
	var round = _round(1, 1, "u", Vector2i(5, 1))
	runner.assert_true(rules.click(round, Vector2i(1, 3)).outcome == Outcome.NEXT_CLUE, "R9 first miss gives next clue")
	round.clue_index = 0
	runner.assert_true(rules.click(round, Vector2i(3, 3)).outcome == Outcome.NARROW, "R9 second miss narrows")
	runner.assert_true(round.clue_index == 0 and round.misses == 0 and round.dead.size() == 2, "R9 clue kept, misses reset")

func _test_close_and_far(runner: Node) -> void:
	var around: Array = []
	for row in range(1, 4):
		for column in range(1, 4):
			if Vector2i(column, row) != Vector2i(2, 2):
				around.append(Vector2i(column, row))
	_same(runner, _second_miss(1, 1, "c", Vector2i(4, 1)).cells, around, "R10 close cells")
	runner.assert_true(_second_miss(1, 1, "c", Vector2i(3, 3)).outcome == Outcome.NEXT_CLUE, "R10 close threshold")
	var far_sets = {1: [5, 5], 2: [5, 1], 3: [1, 5], 4: [1, 1]}
	for number in far_sets:
		var near: Vector2i = RrkGetYourBearingsRules.landmarks(1)[number] + Vector2i(1, 0)
		var expected = _row(far_sets[number][0], 5)
		for cell in _column(far_sets[number][1], 5):
			if not expected.has(cell):
				expected.append(cell)
		_same(runner, _second_miss(1, number, "n", near).cells, expected, "R10 far cells %d" % number)
	runner.assert_true(_second_miss(1, 1, "n", Vector2i(5, 1)).outcome == Outcome.NEXT_CLUE, "R10 far threshold")
	runner.assert_true(_second_miss(2, 1, "c", Vector2i(5, 1)).outcome == Outcome.NEXT_CLUE, "R10 level 2 close")
	runner.assert_true(_second_miss(2, 1, "n", Vector2i(3, 3)).outcome == Outcome.NEXT_CLUE, "R10 level 2 far")

func _test_no_narrowing(runner: Node) -> void:
	runner.assert_true(_second_miss(2, 12, "u", Vector2i(1, 5)).outcome == Outcome.NEXT_CLUE, "R11 row clue")
	for level in [3, 4]:
		runner.assert_true(_second_miss(level, 1, "u", Vector2i(1, 5)).outcome == Outcome.NEXT_CLUE, "R11 level %d" % level)

func _test_demo(runner: Node) -> void:
	var ends = {1: 1, 2: 6, 3: 7, 4: 1}
	for level in ends:
		runner.assert_true(RrkGetYourBearingsRules.demo_start(level) == (-1 if level == 3 else 0), "R12 start %d" % level)
		runner.assert_true(not RrkGetYourBearingsRules.demo_done(level, ends[level] - 1), "R12 not done %d" % level)
		runner.assert_true(RrkGetYourBearingsRules.demo_done(level, ends[level]), "R12 done %d" % level)
		_same(runner, RrkGetYourBearingsRules.demo_cells(level, 0), [], "R12 step 0 level %d" % level)
		_same(runner, RrkGetYourBearingsRules.demo_cells(level, ends[level]), [], "R12 end step level %d" % level)
	for step in range(1, 6):
		_same(runner, RrkGetYourBearingsRules.demo_cells(2, step), _row(step, 5), "R12 row %d" % step)
	for step in range(1, 7):
		_same(runner, RrkGetYourBearingsRules.demo_cells(3, step), _column(step, 6), "R12 column %d" % step)

func _test_pictures(runner: Node) -> void:
	var cels = [0, 1, 2, 3, 4, 5, 7, 8, 9, 10, 11, 12]
	for counter in range(1, 13):
		runner.assert_true(RrkGetYourBearingsRules.reward_cel(counter, false) == cels[counter - 1], "R13 cel %d" % counter)
		var resting = -1 if counter % 3 == 0 else cels[counter - 1]
		runner.assert_true(RrkGetYourBearingsRules.resting_cel(counter) == resting, "R13 resting %d" % counter)
	runner.assert_true(RrkGetYourBearingsRules.resting_cel(0) == -1, "R13 resting 0")
	runner.assert_true(RrkGetYourBearingsRules.reward_cel(7, true) == 6, "R13 bonus cel")
	var points = [[513, 324], [484, 318], [484, 318], [525, 343], [482, 343], [482, 343], [519, 329], [515, 370], [494, 367], [494, 367], [513, 375], [481, 346], [481, 346]]
	for cel in range(points.size()):
		runner.assert_true(RrkGetYourBearingsRules.picture_point(cel) == Vector2i(points[cel][0], points[cel][1]), "R13 point %d" % cel)
