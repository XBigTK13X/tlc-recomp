extends RefCounted

const Placing = RrsEmailLetter.Placing
const Verdict = RrsEmailLetter.Verdict

const EMPTY = RrsEmailLetter.EMPTY
const LEFT = RrsEmailLetter.LEFT
const RIGHT = RrsEmailLetter.RIGHT

func run(runner: Node) -> void:
	_test_level(runner)
	_test_letter_edge(runner)
	_test_nearest_blank(runner)
	_test_entry_counter(runner)
	_test_flight_steps(runner)

func _test_level(runner: Node) -> void:
	var levels = [3, 7, 11].map(func(activity): return RrsEmailRules.level_for(activity))
	runner.assert_eq(levels, [0, 1, 2], "email activities 3, 7, 11 are levels 0, 1, 2")
	runner.assert_eq([RrsEmailRules.level_for(-8), RrsEmailRules.level_for(40)], [0, 2], "the email level is held in range")

func _test_letter_edge(runner: Node) -> void:
	var inside = [Vector2i(0, 0), Vector2i(426, 479)].map(func(point): return RrsEmailRules.is_on_letter(point))
	var outside = [Vector2i(427, 0), Vector2i(0, 480), Vector2i(-1, 0), Vector2i(0, -1)].map(
		func(point): return RrsEmailRules.is_on_letter(point))
	runner.assert_eq([inside, outside], [[true, true], [false, false, false, false]], "the letter ends at 426 and 479")

func _test_nearest_blank(runner: Node) -> void:
	var centres = [Vector2i(100, 100), Vector2i(300, 100), Vector2i(100, 300)]
	runner.assert_eq(RrsEmailRules.nearest_blank(Vector2i(290, 120), centres), 1, "the nearest blank takes the piece")
	runner.assert_eq(RrsEmailRules.nearest_blank(Vector2i(0, 2000), centres), 2, "a blank far away still takes it")
	runner.assert_eq(RrsEmailRules.nearest_blank(Vector2i(200, 100), centres), 1, "the later blank wins a tie")

func _test_entry_counter(runner: Node) -> void:
	var entries: Array = []
	var last = -1
	for count in [2, 2, 4, 2]:
		last = RrsEmailRules.next_entry(last, count)
		entries.append(last)
	runner.assert_eq(entries, [0, 1, 2, 0], "one counter runs through tables of different length")

func _test_flight_steps(runner: Node) -> void:
	runner.assert_eq(RrsEmailRules.flight_step(Vector2i(0, 0), Vector2i(11, 7)), Vector2i(2, 1), "a flight step is cut toward zero")
	runner.assert_eq(RrsEmailRules.flight_step(Vector2i(11, 7), Vector2i(0, 0)), Vector2i(-2, -1), "a backward step is cut toward zero")
