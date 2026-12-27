extends RefCounted

const SEED = 5151
const DEALS = 600
const ANIMAL_COUNT = 20
const WIDTH = 60
const LINE_THROW = [[8, -100], [9, -50], [8, -10], [9, 30], [8, 58]]
const LOG_THROW = [[8, -130], [8, -60], [8, -10], [8, 35], [8, 65]]
const LEVEL_ROWS = [6, 7, 8]
const LOG = RrfAnimalRiddlesAnimal.LOG_LINE
const HIDDEN = RrfAnimalRiddlesAnimal.HIDDEN_LINE

func run(runner: Node) -> void:
	_test_deal_riddle(runner)
	_test_deal_animals(runner)
	_test_greeting(runner)
	_test_speeches(runner)
	_test_launch(runner)
	_test_riding(runner)
	_test_line_frames(runner)
	_test_reach(runner)
	_test_blocked_flaps(runner)
	_test_one_line_per_press(runner)
	_test_column_lock(runner)
	_test_throw_to_line(runner)
	_test_throw_to_log(runner)
	_test_fitting(runner)
	_test_solved(runner)
	_test_rush_and_shift(runner)

func _table() -> Dictionary:
	var levels: Array = []
	for level_index in LEVEL_ROWS.size():
		var rows: Array = []
		for row in LEVEL_ROWS[level_index]:
			var clues: Array = [float(row)] if level_index < 2 else [float(row), float(row + 1)]
			var right: Array = [0.0, 1.0, 2.0, 3.0, -1.0, -1.0, -1.0, -1.0, -1.0, -1.0] if row == 0 else [0.0, 1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 7.0, -1.0]
			rows.append({"clues": clues, "text": "riddle%d_%d" % [level_index, row], "right": right, "wrong": [10.0, 11.0, 12.0, 13.0, -1.0, 10.0]})
		levels.append(rows)
	return {
		"levels": levels,
		"first_visit": ["visit0", "voice0", "visit1", "voice1"],
		"voice_clips": ["voice0", "voice1"],
		"button_help": ["buttons0", "buttons1"],
		"greeting": "hello",
		"riddle_openers": ["opener0", "opener1", "opener2", "opener3", "opener4"],
		"clue_base": 100.0,
		"clue_joint": "joint",
		"found": "found",
		"animal_base": 500.0,
		"idle": ["idle0", "idle1", "idle2"],
		"praise": ["praise0", "praise1", "praise2"],
		"summary_openers": ["summary0", "summary1"],
		"reward_ends": ["end0", "end1", "end2"],
		"gestures": {"lever": "lever", "out": "out", "back": "back"},
	}

func _rules(seed_value: int = SEED) -> RrfAnimalRiddlesRules:
	var random_pick = RrfRandomPick.new()
	random_pick.random.seed = seed_value
	return RrfAnimalRiddlesRules.create(_table(), random_pick)

func _boxes() -> Array[Rect2i]:
	var boxes: Array[Rect2i] = []
	for ii in ANIMAL_COUNT:
		boxes.append(Rect2i(10, 5, WIDTH, 50))
	return boxes

func _machine() -> RrfAnimalRiddlesMachine:
	var machine = RrfAnimalRiddlesMachine.create(_boxes(), LINE_THROW, LOG_THROW)
	var loaded: Array[Dictionary] = []
	for ii in 7:
		loaded.append({"animal": ii, "fits": ii < 4})
	machine.load_animals(loaded)
	return machine

func _put(machine: RrfAnimalRiddlesMachine, place: int, line: int, center: int) -> RrfAnimalRiddlesAnimal:
	var placed = machine.animals()[place]
	placed.line = line
	placed.position = Vector2i(center - WIDTH / 2, 200)
	return placed

func _ticks(machine: RrfAnimalRiddlesMachine, count: int, launches: bool = false) -> Array:
	var events: Array = []
	for ii in count:
		for event in machine.tick(launches):
			events.append([ii, event["event"], event["place"]])
	return events

func _edge(line: int, column: int) -> int:
	return 161 + 108 * column - 42 * line

func _clips(speech: Array[Dictionary]) -> Array:
	return speech.map(func(part): return "show" if part.has("button_show") else (part["gesture"] if part.has("gesture") else part["speaker"] + ":" + part["clip"]))

func _test_deal_riddle(runner: Node) -> void:
	for level_index in LEVEL_ROWS.size():
		var rules = _rules()
		var texts: Array = []
		for ii in DEALS:
			rules.deal(level_index + 1)
			texts.append(rules.text())
		var from_level = texts.all(func(dealt): return dealt.begins_with("riddle%d_" % level_index))
		var fresh = range(4, DEALS).all(func(ii): return not texts.slice(ii - 4, ii).has(texts[ii]))
		var distinct: Dictionary = {}
		for dealt in texts:
			distinct[dealt] = true
		runner.assert_true(from_level and fresh and distinct.size() == LEVEL_ROWS[level_index], "level %d deals every riddle of its list, none of the last four" % (level_index + 1))
		runner.assert_true(rules.clues().size() == (1 if level_index < 2 else 2), "level %d clue count" % (level_index + 1))

func _test_deal_animals(runner: Node) -> void:
	var rules = _rules()
	var sound = true
	var orders: Dictionary = {}
	for ii in DEALS:
		rules.deal(1)
		var dealt = rules.animals()
		var distinct: Dictionary = {}
		for entry in dealt:
			distinct[entry["animal"]] = true
		var right = dealt.filter(func(entry): return entry["fits"]).map(func(entry): return entry["animal"])
		var wrong = dealt.filter(func(entry): return not entry["fits"]).map(func(entry): return entry["animal"])
		sound = sound and right.size() == 4 and wrong.size() == 3 and distinct.size() == 7
		sound = sound and right.all(func(animal): return animal >= 0 and animal < 10) and wrong.all(func(animal): return animal >= 10)
		orders[str(dealt.map(func(entry): return entry["fits"]))] = true
	runner.assert_true(sound, "four fitting and three other animals, all different, none empty")
	runner.assert_true(orders.size() > 10, "launch order varies")

func _test_greeting(runner: Node) -> void:
	var rules = _rules()
	runner.assert_true(_clips(rules.greeting(true)) == ["babs:visit0", "voice:voice0", "babs:visit1", "voice:voice1", "babs:buttons0", "show", "babs:buttons1"], "first visit greeting")
	runner.assert_true(_clips(rules.greeting(false)) == ["babs:hello"], "later greeting")

func _test_speeches(runner: Node) -> void:
	var rules = _rules()
	rules.deal(1)
	var clue = "babs:%d" % (100 + rules.clues()[0])
	var riddle = _clips(rules.riddle_speech())
	runner.assert_true(riddle.size() == 2 and riddle[0].begins_with("babs:opener") and riddle[1] == clue, "riddle speech with one clue")
	rules.deal(3)
	var first = 100 + rules.clues()[0]
	var second = 100 + rules.clues()[1]
	var clue_pair = ["babs:%d" % first, "babs:joint", "babs:%d" % second]
	runner.assert_true(_clips(rules.riddle_speech()).slice(1) == clue_pair, "riddle speech with two clues")
	var helps: Array = []
	for ii in 6:
		helps.append(_clips(rules.help_speech()).has("show"))
	runner.assert_true(range(1, 6).all(func(ii): return helps[ii] != helps[ii - 1]), "help alternates")
	var idles: Dictionary = {}
	var rewards_sound = true
	var ends: Dictionary = {}
	for ii in DEALS:
		idles[str(_clips(rules.idle_speech()))] = true
		var reward = _clips(rules.reward_speech())
		rewards_sound = rewards_sound and reward[0].begins_with("babs:praise") and reward[1] == "out" and reward[2].begins_with("babs:summary") and reward[3] == "back" and reward.slice(4, 7) == clue_pair
		ends[str(reward.slice(7))] = true
	var expected_idles = [str(["out", "babs:idle0", "back"]), str(["babs:idle1"]), str(["babs:idle2"])]
	var expected_ends = [str(["out", "babs:end0", "back"]), str(["babs:end1"]), str(["babs:end2"])]
	runner.assert_true(idles.size() == 3 and expected_idles.all(func(speech): return idles.has(speech)), "every idle speech")
	runner.assert_true(rewards_sound, "reward speech order")
	runner.assert_true(ends.size() == 3 and expected_ends.all(func(speech): return ends.has(speech)), "every reward end")
	runner.assert_true(_clips(rules.found_speech(7)) == ["babs:found", "babs:507"], "found speech")
	runner.assert_true(_clips(rules.refused_speech()) == ["lever"], "refused speech")

func _test_launch(runner: Node) -> void:
	var machine = _machine()
	runner.assert_true(_ticks(machine, 1, true) == [[0, "launched", 1]], "place 1 enters first")
	runner.assert_true(machine.animals()[1].position == Vector2i(-86, 279), "entry position and first move")
	runner.assert_true(_ticks(machine, 1, true).is_empty(), "none while an animal is at the entrance")
	machine.animals()[1].position.x = 47
	runner.assert_true(_ticks(machine, 2, true) == [[1, "launched", 2]], "place 2 once the entrance is free")
	var idle = _machine()
	runner.assert_true(_ticks(idle, 3).is_empty(), "no launch when launches are off")
	var lone = _machine()
	for place in [0, 2, 3, 4, 5, 6]:
		_put(lone, place, 0, 300)
	runner.assert_true(_ticks(lone, 1, true) == [[0, "launched", 1]], "the only waiting animal enters")
	lone.animals()[1].hide()
	runner.assert_true(_ticks(lone, 1, true).is_empty(), "the last launched is passed over")

func _test_riding(runner: Node) -> void:
	var machine = _machine()
	for line in 3:
		_put(machine, line, line, 300)
	_ticks(machine, 1)
	var centers = [0, 1, 2].map(func(place): return machine.animals()[place].center())
	runner.assert_true(centers == [304, 296, 304], "lines 0 and 2 go right, line 1 left")
	var right = _put(machine, 0, 0, 0)
	right.position.x = 636
	var left = _put(machine, 1, 1, 0)
	left.position.x = -WIDTH + 3
	var entering = _put(machine, 2, 2, 0)
	entering.position.x = -100
	_ticks(machine, 1)
	runner.assert_true(right.line == HIDDEN and left.line == HIDDEN, "off the edges is waiting again")
	runner.assert_true(entering.line == 2, "line 2 keeps animals left of the screen")

func _test_line_frames(runner: Node) -> void:
	var machine = _machine()
	_ticks(machine, 1)
	runner.assert_true([0, 1, 2].map(func(line): return machine.line_frame(line)) == [4, 19, 4], "line pieces move by line")
	_ticks(machine, 5)
	runner.assert_true([0, 1, 2].map(func(line): return machine.line_frame(line)) == [1, 22, 1], "line frames wrap at 23")
	machine.load_animals([])
	runner.assert_true([0, 1, 2].map(func(line): return machine.line_frame(line)) == [1, 22, 1], "a new riddle does not move the belts")
	machine.rush()
	_ticks(machine, 1)
	runner.assert_true([0, 1, 2].map(func(line): return machine.line_frame(line)) == [4, 19, 4], "line frames at rush speed")

func _test_reach(runner: Node) -> void:
	for line in 3:
		var edge = _edge(line, 1)
		var cases = [[edge - 21, false], [edge - 20, true], [edge + 63, true], [edge + 64, false]]
		for case in cases:
			var machine = _machine()
			_put(machine, 3, line, case[0])
			runner.assert_true(machine.press(1)["threw"].has(3) == case[1], "line %d reach at %d" % [line, case[0] - edge])
	var pair = _machine()
	_put(pair, 4, 0, _edge(0, 1) + 10)
	_put(pair, 2, 0, _edge(0, 1) + 30)
	runner.assert_true(pair.press(1)["threw"] == [2], "one animal per line, the first by place")

func _test_blocked_flaps(runner: Node) -> void:
	var blocked = _machine()
	_put(blocked, 0, LOG, _edge(-1, 1) + 20)
	_put(blocked, 1, 0, _edge(0, 1) + 20)
	var pressed = blocked.press(1)
	runner.assert_true(not pressed["opened"].has(0) and pressed["threw"].is_empty(), "a flap under a taken hollow stays shut")
	var lifted = _machine()
	_put(lifted, 0, 0, _edge(0, 1) + 20)
	_put(lifted, 1, 1, _edge(1, 1) + 20)
	var both = lifted.press(1)
	runner.assert_true(both["opened"] == [0, 1, 2] and both["threw"] == [0, 1], "a flap opens when its blocker is thrown by the same press")
	var empty = _machine().press(2)
	runner.assert_true(empty["opened"] == [0, 1, 2] and empty["threw"].is_empty(), "empty flaps open and throw nothing")

func _test_one_line_per_press(runner: Node) -> void:
	var machine = _machine()
	_put(machine, 0, 1, _edge(1, 1) + 50)
	var pressed = machine.press(1)
	runner.assert_true(pressed["threw"] == [0] and machine.animals()[0].line == 0, "an animal is thrown one line per press")

func _test_column_lock(runner: Node) -> void:
	var machine = _machine()
	machine.press(1)
	runner.assert_true(machine.press(1)["opened"].is_empty(), "the pressed column is locked")
	runner.assert_true(not machine.press(2)["opened"].is_empty(), "other columns are free")
	_ticks(machine, 6)
	runner.assert_true(machine.press(1)["opened"].is_empty(), "still locked after 6 ticks")
	_ticks(machine, 1)
	runner.assert_true(not machine.press(1)["opened"].is_empty(), "free after 7 ticks")

func _test_throw_to_line(runner: Node) -> void:
	var machine = _machine()
	var thrown = _put(machine, 0, 2, _edge(2, 1) + 20)
	var start = thrown.position
	machine.press(1)
	runner.assert_true(thrown.line == 1 and not thrown.is_riding(), "a thrown animal takes its new line at once")
	var events: Array = []
	var positions: Array = []
	for ii in 5:
		events.append_array(_ticks(machine, 1))
		positions.append(thrown.position - start)
	runner.assert_true(positions == [Vector2i(8, -100), Vector2i(17, -150), Vector2i(25, -160), Vector2i(34, -130), Vector2i(42, -72)], "throw positions")
	runner.assert_true(events == [[0, "landed", 0]] and thrown.is_riding(), "landed at the fifth tick")
	var landed = thrown.position.x
	_ticks(machine, 1)
	runner.assert_true(thrown.position.x == landed - 4, "rides the other way")

func _test_throw_to_log(runner: Node) -> void:
	for column in 4:
		for offset in [-20, 63]:
			var machine = _machine()
			var thrown = _put(machine, 0, 0, _edge(0, column) + offset)
			machine.press(column)
			_ticks(machine, 5)
			runner.assert_true(thrown.line == LOG and thrown.center() == 228 + 105 * column, "column %d from %d lands on its hollow" % [column, offset])

func _test_fitting(runner: Node) -> void:
	var machine = _machine()
	var found: Array = []
	for column in 4:
		_put(machine, column, 0, _edge(0, column) + 20)
		machine.press(column)
		for ii in 5:
			for event in machine.tick(false):
				if event["event"] == "found":
					found.append([event["place"], event["order"]])
	runner.assert_true(found == [[0, 0], [1, 1], [2, 2], [3, 3]], "found in order")
	_ticks(machine, 40)
	runner.assert_true([0, 1, 2, 3].all(func(place): return machine.animals()[place].line == LOG), "right animals stay")
	var other = _machine()
	var wrong = _put(other, 5, 0, _edge(0, 1) + 20)
	other.press(1)
	runner.assert_true(_ticks(other, 5) == [[4, "refused", 5]], "a wrong animal is refused")
	var resting = wrong.position.y
	var events: Array = []
	var claws: Array = []
	for tick in range(1, 22):
		for event in other.tick(false):
			events.append([tick, event["event"]])
		claws.append(other.claw(1))
		if tick == 20:
			_put(other, 6, 0, _edge(0, 1) + 20)
			other.press(1)
			runner.assert_true(other.animals()[6].line == 0, "the taken hollow blocks the flap")
			other.animals()[6].hide()
	runner.assert_true(events == [[10, "claw_down"], [16, "claw_up"], [21, "gone"]], "claw events")
	runner.assert_true(claws.slice(0, 9).all(func(claw): return claw.is_empty()) and claws[20].is_empty(), "claw hidden before and after")
	var drops = claws.slice(9, 20).map(func(claw): return [claw["frame"], claw["drop"]])
	runner.assert_true(drops == [[0, -136], [0, -102], [0, -68], [0, -34], [0, 0], [1, 0], [1, -34], [1, -68], [1, -102], [1, -136], [1, -170]], "claw frames and drops")
	runner.assert_true(wrong.position.y == resting - 170 and wrong.line == HIDDEN, "carried away and waiting again")
	_ticks(other, 2)
	_put(other, 6, 0, _edge(0, 1) + 20)
	runner.assert_true(other.press(1)["threw"] == [], "the column is still locked from the last press")
	_ticks(other, 7)
	_put(other, 6, 0, _edge(0, 1) + 20)
	runner.assert_true(other.press(1)["threw"] == [6], "the hollow is free after the claw")
	var again = _machine()
	for place in [0, 1, 2, 3, 4, 6]:
		_put(again, place, 0, 300)
	runner.assert_true(_ticks(again, 1, true) == [[0, "launched", 5]], "a removed animal can be launched again")

func _test_solved(runner: Node) -> void:
	var machine = _machine()
	for place in 3:
		_put(machine, place, LOG, 228 + 105 * place)
	_put(machine, 4, LOG, 543)
	runner.assert_true(not machine.is_solved(), "a refused animal does not count")
	var last = _put(machine, 3, LOG, 543)
	last.throw_step = 4
	runner.assert_true(not machine.is_solved(), "not while the fourth is in a throw")
	last.throw_step = -1
	runner.assert_true(machine.is_solved(), "solved with four fitting animals on the log")

func _test_rush_and_shift(runner: Node) -> void:
	var machine = _machine()
	for line in 3:
		_put(machine, 4 + line, line, 320)
	var resting = _put(machine, 0, LOG, 228)
	machine.rush()
	_ticks(machine, 30)
	runner.assert_true([4, 5, 6].all(func(place): return not machine.animals()[place].is_shown()), "rush clears all lines")
	runner.assert_true(resting.center() == 228, "the log does not move by itself")
	machine.shift_log(24)
	runner.assert_true(resting.center() == 252, "the log shifts right")
	machine.shift_log(480)
	_ticks(machine, 1)
	runner.assert_true(not resting.is_shown(), "shifted past the screen is hidden")
