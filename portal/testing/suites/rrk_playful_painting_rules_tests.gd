extends RefCounted

const Rules = preload("res://game/rrk/playful_painting/playful_painting_rules.gd")

const SEED = 7
const DRAWS = 100
const FIRST_POINT = Vector2i(20, 30)
const SECOND_POINT = Vector2i(40, 50)
const OTHER_POINT = Vector2i(200, 210)

func run(runner: Node) -> void:
	_test_start_and_colors(runner)
	_test_pictures(runner)
	_test_records(runner)
	_test_restore(runner)
	_test_effects(runner)

func _rules(saved: Array = []) -> Rules:
	var rng = RandomNumberGenerator.new()
	rng.seed = SEED
	return Rules.create(saved, rng)

func _near_first(point: Vector2i) -> bool:
	return point == FIRST_POINT or point == SECOND_POINT

func _test_start_and_colors(runner: Node) -> void:
	var rules = _rules()
	runner.assert_true(rules.picture == 0 and rules.color == 0 and rules.fill_index() == -1, "rule 1 starts at picture 0 with no color")
	var previous = rules.select_color(1)
	var ok = previous == 0 and rules.fill_index() == 215
	ok = ok and rules.select_color(16) == 1 and rules.fill_index() == 10
	ok = ok and rules.select_color(0) == 16 and rules.select_color(19) == 16 and rules.color == 16
	runner.assert_true(ok, "rule 2 a color sets its palette index and returns the previous one")

func _test_pictures(runner: Node) -> void:
	var rules = _rules()
	rules.select_color(4)
	var ok = rules.step_picture(-1) == 9 and rules.step_picture(1) == 0 and rules.step_picture(1) == 1
	runner.assert_true(ok and rules.color == 4, "rule 3 pictures wrap and the color stays")

func _test_records(runner: Node) -> void:
	var rules = _rules()
	rules.record_fill(FIRST_POINT, 215, _near_first)
	rules.record_fill(OTHER_POINT, 216, func(_point): return false)
	rules.step_picture(1)
	rules.record_fill(FIRST_POINT, 217, _near_first)
	rules.step_picture(-1)
	rules.record_fill(SECOND_POINT, 218, _near_first)
	var first = rules.fills_of(0)
	var ok = first == [[0, OTHER_POINT.x, OTHER_POINT.y, 216], [0, SECOND_POINT.x, SECOND_POINT.y, 218]]
	runner.assert_true(ok and rules.fills_of(1).size() == 1, "rule 4 a fill replaces records in its region on this picture only")
	rules.erase()
	runner.assert_true(rules.fills_of(0).is_empty() and rules.fills_of(1).size() == 1, "rule 5 erase empties this picture only")

func _test_restore(runner: Node) -> void:
	var good = [[2, 5, 6, 215], [2, 7, 8, 216], [3, 1, 1, 214]]
	var bad = [[10, 5, 5, 215], [-1, 5, 5, 215], [0, 424, 5, 215], [0, 5, 426, 215], [0, 5, 5, 3], [0, 5, 5], "text", [0, "a", 5, 215]]
	var rules = _rules(good + bad)
	runner.assert_true(rules.saved() == good and _rules(rules.saved()).saved() == good, "rule 6 saved records round trip and bad ones are dropped")
	var floats = _rules(JSON.parse_string(JSON.stringify(good)))
	runner.assert_true(floats.saved() == good and Rules.cleaned(null).is_empty(), "rule 6 records survive JSON")

func _test_effects(runner: Node) -> void:
	var rules = _rules()
	var again = _rules()
	var seen: Dictionary = {}
	var same = true
	for ii in DRAWS:
		var number = rules.next_effect()
		seen[number] = true
		same = same and number == again.next_effect()
	var numbers = seen.keys()
	numbers.sort()
	runner.assert_true(numbers == [1, 2, 3, 4, 5] and same, "rule 7 five seeded effects")
