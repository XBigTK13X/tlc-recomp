extends RefCounted

const NOTHING = RrfPicturePaintingRules.NOTHING
const STAMP = RrfPicturePaintingRules.STAMP
const THIN = RrfPicturePaintingRules.THIN
const THICK = RrfPicturePaintingRules.THICK
const BUCKET = RrfPicturePaintingRules.BUCKET
const ERASER = RrfPicturePaintingRules.ERASER
const LEFT = RrfPicturePaintingRules.RUB_LEFT
const RIGHT = RrfPicturePaintingRules.RUB_RIGHT

const SEED = 65
const DRAWS = 800

func run(runner: Node) -> void:
	_test_start(runner)
	_test_holder(runner)
	_test_color(runner)
	_test_stamp(runner)
	_test_ink(runner)
	_test_saves(runner)
	_test_counts(runner)
	_test_counted_once(runner)
	_test_fill(runner)
	_test_rub(runner)
	_test_offsets(runner)
	_test_speeches(runner)
	_test_chatter(runner)
	_test_farewell(runner)

func _random_pick(seed_value: int) -> RrfRandomPick:
	var random_pick = RrfRandomPick.new()
	random_pick.random.seed = seed_value
	return random_pick

func _rules(seed_value: int = SEED) -> RrfPicturePaintingRules:
	return RrfPicturePaintingRules.create(_random_pick(seed_value))

func _speeches(seed_value: int = SEED) -> RrfPicturePaintingSpeeches:
	return RrfPicturePaintingSpeeches.create(_table(), _random_pick(seed_value))

func _table() -> Dictionary:
	return {
		"turn_to_player": "turn", "turn_back": "back", "glance": "glance", "glance_back": "return",
		"first_visit_opening": "hello", "first_visit_closing": _ids("closing", 4), "help_opening": "help",
		"tour": {"slots": "slots", "tools": "tools", "colors": "colors", "stamps": _ids("stamps", 2)},
		"greetings": _ids("greeting", 3), "hand_full": _ids("full", 2), "slot_names": _ids("name", 4),
		"idle": _ids("idle", 3), "remarks": _ids("remark", 6), "painting_gestures": _ids("gesture", 3),
		"farewells": _ids("farewell", 3), "new_picture_farewells": _ids("new", 4), "slot_sound": "click",
	}

func _ids(prefix: String, count: int) -> Array:
	return range(count).map(func(index): return prefix + str(index))

func _marks(speech: Array[Dictionary]) -> Array:
	return speech.map(func(line):
		if line.has("show"):
			return "show:" + line["show"]
		if line.has("sound"):
			return "sound:" + line["sound"]
		return line["clip"])

func _painted(rules: RrfPicturePaintingRules, is_empty: bool = false) -> void:
	rules.press_holder(THIN)
	rules.use_on_canvas()
	rules.note_canvas(is_empty)
	rules.put_back()

func _test_start(runner: Node) -> void:
	var rules = _rules()
	runner.assert_true(rules.held() == NOTHING and rules.color() == 5 and rules.stamp() == 0, "R1 hand, color, stamp")
	runner.assert_true(not rules.saw_empty_slot() and not rules.changed_slot(), "R1 no other slot opened")
	var seen = RrfPicturePaintingRules.create(_random_pick(SEED), true)
	runner.assert_true(seen.saw_empty_slot(), "R1 the flag is carried in")

func _test_holder(runner: Node) -> void:
	var is_sound = true
	for first in [THIN, THICK, BUCKET, ERASER, STAMP]:
		for second in [THIN, THICK, BUCKET, ERASER, STAMP]:
			var rules = _rules()
			is_sound = is_sound and rules.press_holder(first) == NOTHING and rules.held() == first
			is_sound = is_sound and rules.press_holder(second) == first and rules.held() == NOTHING
	runner.assert_true(is_sound, "R2 a holder takes with an empty hand and else only puts back")
	var empty = _rules()
	runner.assert_true(empty.put_back() == NOTHING and not empty.use_on_canvas(), "R2 an empty hand does nothing")

func _test_color(runner: Node) -> void:
	var rules = _rules()
	runner.assert_true(not rules.choose_color(5) and rules.choose_color(2) and rules.color() == 2, "R3 empty hand")
	rules.press_holder(STAMP)
	runner.assert_true(rules.choose_color(7) and not rules.choose_color(7), "R3 with something held")
	runner.assert_true(rules.color() == 7 and rules.held() == STAMP, "R3 the hand keeps its thing")

func _test_stamp(runner: Node) -> void:
	var rules = _rules()
	runner.assert_true(rules.turn_stamp(-1) and rules.stamp() == 10, "R4 back from the first")
	runner.assert_true(rules.turn_stamp(1) and rules.stamp() == 0, "R4 on from the last")
	rules.press_holder(STAMP)
	runner.assert_true(not rules.turn_stamp(1) and rules.stamp() == 0, "R4 refused with a stamp held")
	rules.put_back()
	rules.press_holder(BUCKET)
	runner.assert_true(rules.turn_stamp(1) and rules.stamp() == 1, "R4 allowed with a tool held")

func _test_ink(runner: Node) -> void:
	var rules = _rules()
	var inks: Array = []
	for color in RrfPicturePaintingRules.COLOR_COUNT:
		rules.choose_color(color)
		inks.append(rules.ink())
	runner.assert_true(inks == range(184, 192), "R5 ink of every color " + str(inks))
	rules.press_holder(ERASER)
	runner.assert_true(rules.ink() == RrfPicturePaintingRules.WHITE, "R5 the eraser is white")

func _test_saves(runner: Node) -> void:
	for has_picture in [false, true]:
		var rules = _rules()
		rules.open_slot(1, has_picture)
		runner.assert_true(not rules.saves(false) and not rules.saves(true), "R6 not unpainted")
		_painted(rules)
		runner.assert_true(rules.saves(false), "R6 painted")
		runner.assert_true(rules.saves(true) == has_picture, "R6 empty only over a picture")

func _test_counts(runner: Node) -> void:
	var rules = _rules()
	rules.open_slot(0, false)
	runner.assert_true(not rules.counts_round(), "R7 not unpainted")
	_painted(rules)
	runner.assert_true(rules.counts_round(), "R7 an empty slot painted")
	rules.note_canvas(true)
	runner.assert_true(not rules.counts_round(), "R7 painted and erased")
	var repainted = _rules()
	repainted.open_slot(0, true)
	_painted(repainted)
	runner.assert_true(not repainted.counts_round(), "R7 a picture repainted before an empty slot")
	repainted.change_slot(1, false)
	repainted.change_slot(0, true)
	runner.assert_true(not repainted.counts_round(), "R7 not unpainted after an empty slot")
	_painted(repainted)
	runner.assert_true(repainted.counts_round(), "R7 a picture repainted after an empty slot")

func _test_counted_once(runner: Node) -> void:
	var rules = _rules()
	rules.open_slot(2, false)
	_painted(rules)
	rules.note_counted()
	rules.note_canvas(false)
	runner.assert_true(not rules.counts_round() and not rules.saves(false), "R8 nothing counts twice")
	_painted(rules)
	runner.assert_true(not rules.change_slot(2, true), "R8 the current slot is refused")
	runner.assert_true(rules.counts_round() and not rules.changed_slot() and rules.slot() == 2, "R8 all is kept")
	runner.assert_true(rules.saves(true) == false, "R8 the slot is still taken as empty")
	runner.assert_true(rules.change_slot(3, true) and rules.changed_slot() and rules.slot() == 3, "R8 another slot")
	runner.assert_true(not rules.counts_round() and not rules.saves(false), "R8 the new slot is unpainted")

func _test_fill(runner: Node) -> void:
	var is_cycle = true
	var places: Dictionary = {}
	for seed_value in 30:
		var rules = _rules(seed_value)
		var taken = range(12).map(func(_index): return rules.takes_paint())
		is_cycle = is_cycle and taken.slice(0, 3).count(true) == 2
		for ii in range(3, taken.size()):
			is_cycle = is_cycle and taken[ii] == taken[ii - 3]
		places[taken.find(false)] = true
	runner.assert_true(is_cycle, "R9 two of every three in a cycle of three")
	runner.assert_true(places.size() == 3, "R9 the order is drawn")

func _test_rub(runner: Node) -> void:
	for step in [10, -10]:
		var rules = _rules()
		rules.begin_rub(100)
		var first = RIGHT if step > 0 else LEFT
		runner.assert_true(rules.rub(100 + step) == first, "R10 the first move sounds " + str(step))
		runner.assert_true(rules.rub(100 + 2 * step) == NOTHING, "R10 the same direction is silent")
		runner.assert_true(rules.rub(100 + 2 * step) == NOTHING, "R10 a vertical move is silent")
		runner.assert_true(rules.rub(100 + step) == (LEFT if step > 0 else RIGHT), "R10 a turn sounds")
	var still = _rules()
	still.begin_rub(50)
	runner.assert_true(still.rub(50) == LEFT, "R10 a vertical first move is left")
	var pressed = _rules()
	runner.assert_true(pressed.begin_rub(40) == RIGHT, "R10 the first press")
	pressed.rub(60)
	runner.assert_true(pressed.begin_rub(80) == NOTHING, "R10 a press on the way of the last rub")
	pressed.rub(90)
	runner.assert_true(pressed.begin_rub(20) == LEFT, "R10 a press against the last rub")

func _test_offsets(runner: Node) -> void:
	var size = Vector2i(41, 33)
	var things = [THIN, THICK, BUCKET, ERASER, STAMP, NOTHING]
	var offsets = things.map(func(thing): return RrfPicturePaintingRules.hand_offset(thing, size))
	var expected = [Vector2i.ZERO, Vector2i.ZERO, Vector2i(3, 77), size, Vector2i(20, 16), Vector2i.ZERO]
	runner.assert_true(offsets == expected, "R11 hand offsets " + str(offsets))

func _test_speeches(runner: Node) -> void:
	var tour = [
		"slots", "show:slots", "tools", "show:tools", "colors", "show:colors", "stamps0", "stamps1", "show:arrows",
	]
	var first = ["turn", "hello"] + tour + ["closing0", "closing1", "closing2", "closing3", "back"]
	runner.assert_true(_marks(_speeches().greeting(true)) == first, "R12 the first visit greeting")
	runner.assert_true(_marks(_speeches().help(false)) == ["turn", "help"] + tour + ["back"], "R12 help with a tour")
	var speeches = _speeches()
	var greetings: Dictionary = {}
	var full: Dictionary = {}
	var idle: Dictionary = {}
	for ii in DRAWS:
		greetings[",".join(_marks(speeches.greeting(false)))] = true
		full[",".join(_marks(speeches.help(true)))] = true
		idle[",".join(_marks(speeches.idle()))] = true
	var is_greeting = greetings.size() == 3
	for ii in 3:
		is_greeting = is_greeting and greetings.has("turn,greeting%d,back" % ii)
		runner.assert_true(idle.has("glance,idle%d,return" % ii), "R12 idle %d" % ii)
	runner.assert_true(is_greeting and idle.size() == 3, "R12 three later greetings and idle speeches")
	runner.assert_true(full.size() == 2 and full.has("glance,full0,return") and full.has("glance,full1,return"),
		"R12 help with something held")
	for slot in RrfPicturePaintingRules.SLOT_COUNT:
		var named = ["turn", "name%d" % slot, "back"]
		runner.assert_true(_marks(speeches.slot_name(slot, false)) == named, "R12 the current slot %d" % slot)
		runner.assert_true(_marks(speeches.slot_name(slot, true)) == ["sound:click"] + named, "R12 a new slot")

func _test_chatter(runner: Node) -> void:
	var speeches = _speeches()
	var remarks: Array = []
	var gestures: Array = []
	var is_single = true
	for ii in DRAWS:
		var speech = speeches.chatter()
		is_single = is_single and speech.size() == 1 and speech[0].has("clip")
		var clip: String = speech[0]["clip"]
		if clip.begins_with("remark"):
			remarks.append(clip)
		else:
			gestures.append(clip)
	var is_fresh = true
	for ii in range(4, remarks.size()):
		is_fresh = is_fresh and not remarks.slice(ii - 4, ii).has(remarks[ii])
	var is_repeated = range(1, gestures.size()).any(func(index): return gestures[index] == gestures[index - 1])
	runner.assert_true(is_single, "R13 one clip each time")
	runner.assert_true(remarks.size() > DRAWS / 12 and remarks.size() < DRAWS / 6,
		"R13 a remark one time in eight " + str(remarks.size()))
	runner.assert_true(is_fresh, "R13 no remark repeats within five")
	runner.assert_true(is_repeated, "R13 gestures may repeat")

func _test_farewell(runner: Node) -> void:
	var speeches = _speeches()
	for counts_round in [false, true]:
		var changed = _marks(speeches.farewell(true, counts_round, 1))
		runner.assert_true(changed.size() == 2 and changed[0] == "turn" and changed[1].begins_with("farewell"),
			"R14 another slot goes first")
	for slot in RrfPicturePaintingRules.SLOT_COUNT:
		var painted = _marks(speeches.farewell(false, true, slot))
		runner.assert_true(painted == ["turn", "new%d" % slot], "R14 new paint in slot %d" % slot)
	runner.assert_true(_marks(speeches.farewell(false, false, 0)) == ["turn"], "R14 else the turn alone")
