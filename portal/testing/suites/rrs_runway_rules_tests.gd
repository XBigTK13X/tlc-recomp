extends RefCounted

const Kind = RrsRunwayObject.Kind
const Outcome = RrsRunwayCourse.Outcome
const Ending = RrsRunwayEnding.Kind
const Cue = RrsRunwayEnding.Cue

const SEED = 5252
const DEALS = 200
const LONG_LENGTH = 40
const WRONG_CARD = 25
const OBSTACLE_CARD = 35

func run(runner: Node) -> void:
	_test_parts_and_steps(runner)
	_test_deck(runner)
	_test_lanes_drawn(runner)
	_test_obstacles(runner)
	_test_barrier_share(runner)
	_test_length(runner)
	_test_sending(runner)
	_test_running(runner)
	_test_jumping(runner)
	_test_steering(runner)
	_test_hits(runner)
	_test_fitting(runner)
	_test_losing(runner)
	_test_finishing(runner)
	_test_bonus(runner)
	_test_endings(runner)

func _random(offset: int = 0) -> RandomNumberGenerator:
	var random = RandomNumberGenerator.new()
	random.seed = SEED + offset
	return random

func _row(falls: int = 1, barriers: int = 1, lanes: Array = [0.0]) -> Dictionary:
	return {
		"steps_per_second": 8.0, "fitting": [1.0, 2.0], "wrong": [3.0, 4.0],
		"falls": float(falls), "barriers": float(barriers), "obstacle_lanes": lanes,
	}

func _deck(offset: int = 0, length: int = LONG_LENGTH, row: Dictionary = _row()) -> RrsRunwayDeck:
	return RrsRunwayDeck.new(row, length, _random(offset))

func _stacked(card: int, offset: int = 0, row: Dictionary = _row()) -> RrsRunwayDeck:
	var deck = _deck(offset, LONG_LENGTH, row)
	deck.cards.fill(card)
	return deck

func _draw_all(deck: RrsRunwayDeck) -> Array[RrsRunwayObject]:
	var drawn: Array[RrsRunwayObject] = []
	var object = deck.draw()
	while object != null:
		drawn.append(object)
		object = deck.draw()
	return drawn

func _opened(gap: int = 16, length: int = LONG_LENGTH) -> RrsRunwayCourse:
	var course = RrsRunwayCourse.new(_deck(0, length), gap)
	var sam = RrsRunwayRunner.new()
	for ii in RrsRunwayCourse.OPENING_STEPS:
		course.step(sam)
	return course

func _named(outcomes: Array[Dictionary]) -> Array:
	return outcomes.map(func(entry): return entry.outcome)

func _placed(course: RrsRunwayCourse, kind: Kind, event: int, lane: int = 1) -> RrsRunwayObject:
	var object = RrsRunwayObject.new(kind, 0, lane)
	object.event = event
	course.slots[3] = object
	return object

func _steps(course: RrsRunwayCourse, sam: RrsRunwayRunner, count: int) -> Array:
	var seen = []
	for ii in count:
		seen.append_array(_named(course.step(sam)))
	return seen

func _test_parts_and_steps(runner: Node) -> void:
	var parts = [0, 3, 4, 7, 8, 11].map(func(run_number): return RrsRunwayRules.part_of(run_number))
	runner.assert_eq(parts, [0, 0, 1, 1, 2, 2], "runway parts hold four runs")
	var steps = [6.0, 8.0, 10.0].map(func(speed): return RrsRunwayRules.step_milliseconds({"steps_per_second": speed}))
	runner.assert_eq(steps, [166, 125, 100], "runway step lengths are whole milliseconds")
	runner.assert_eq(RrsRunwayRules.mirrored_x(0, 200), 440, "runway mirrored place reaches the right edge")

func _test_deck(runner: Node) -> void:
	var first_fits = true
	for ii in DEALS:
		first_fits = first_fits and _deck(ii).draw().kind == Kind.FITTING
	runner.assert_true(first_fits, "runway first object always fits")
	var deck = _deck()
	var kinds = range(40).map(func(card): return 0 if card < 25 else (1 if card < 35 else 2))
	var shuffled: Array = deck.cards.duplicate()
	shuffled.sort()
	runner.assert_eq(shuffled, range(40), "runway deck holds forty different cards")
	runner.assert_eq([kinds.count(0), kinds.count(1), kinds.count(2)],
		[RrsRunwayDeck.FITTING_CARD_COUNT, RrsRunwayDeck.WRONG_CARD_COUNT, 5], "runway deck is 25, 10, and 5")
	var thrown: int = deck.cards[0]
	var drawn = _draw_all(deck)
	var counts = [0, 0, 0]
	for object in drawn:
		counts[0 if object.kind == Kind.FITTING else (1 if object.kind == Kind.WRONG else 2)] += 1
	var expected = [25, 10, 5]
	expected[kinds[thrown]] -= 1
	expected[0] += 1
	runner.assert_eq(counts, expected, "runway cards are not put back")
	var pictures_fit = drawn.all(func(object): return object.picture in {
		Kind.FITTING: [1, 2], Kind.WRONG: [3, 4], Kind.BARRIER: [10], Kind.FALL: [9]}[object.kind])
	runner.assert_true(pictures_fit, "runway pictures follow the kind")

func _test_lanes_drawn(runner: Node) -> void:
	var apart = true
	for ii in DEALS:
		var drawn = _draw_all(_deck(ii, LONG_LENGTH, _row(0, 0, [])))
		for jj in range(1, drawn.size()):
			apart = apart and drawn[jj].lane != drawn[jj - 1].lane
	runner.assert_true(apart, "runway shapes never come twice running in one lane")
	var moved_on = true
	for ii in DEALS:
		var peek = _random(ii).randi_range(0, 2)
		moved_on = moved_on and RrsRunwayRules.next_draw(3, peek, _random(ii)) == (peek + 1) % 3
	runner.assert_true(moved_on, "runway last lane drawn again gives the next one")

func _test_obstacles(runner: Node) -> void:
	for lanes in [[2.0], [0.0, 2.0]]:
		var taken = {}
		var repeats = false
		for ii in DEALS:
			var deck = _stacked(OBSTACLE_CARD, ii, _row(2, 1, lanes))
			deck.draw()
			var previous = deck.draw()
			var next = deck.draw()
			taken[previous.lane] = true
			repeats = repeats or previous.lane == next.lane
		var seen = taken.keys()
		seen.sort()
		runner.assert_eq(seen, lanes.map(func(lane): return int(lane)), "runway obstacles take the lanes %s" % [lanes])
		runner.assert_true(repeats, "runway obstacle may repeat a lane in %s" % [lanes])
	var kept_apart = true
	for ii in DEALS:
		var deck = _stacked(OBSTACLE_CARD, ii)
		deck.draw()
		var drawn_lane = deck._last_lane
		for jj in 5:
			var object = deck.draw()
			kept_apart = kept_apart and object.lane == 0 and deck._last_lane != drawn_lane
			drawn_lane = deck._last_lane
	runner.assert_true(kept_apart, "runway obstacle leaves the drawn lane as the last")
	var deck = _stacked(OBSTACLE_CARD, 0, _row(0, 0, []))
	deck.draw()
	runner.assert_eq(deck.draw().kind, Kind.WRONG, "runway run without obstacles sends a wrong shape")

func _test_barrier_share(runner: Node) -> void:
	for falls in [1, 2]:
		var barriers = 0
		var total = 3000
		var random = _random(falls)
		for ii in total:
			var deck = RrsRunwayDeck.new(_row(falls, 1), LONG_LENGTH, random)
			deck.cards.fill(OBSTACLE_CARD)
			deck.draw()
			barriers += 1 if deck.draw().kind == Kind.BARRIER else 0
		var share = float(barriers) / total
		runner.assert_true(absf(share - 1.0 / (falls + 1)) < 0.04, "runway barrier is one obstacle in %d" % (falls + 1))

func _test_length(runner: Node) -> void:
	var deck = _stacked(0)
	deck._length = 8
	runner.assert_eq(_draw_all(deck).size(), 8, "runway run stops at its length")
	deck = _stacked(WRONG_CARD)
	deck._length = 8
	for ii in 12:
		deck.draw()
	deck.cards.fill(0)
	var more = _draw_all(deck)
	runner.assert_eq([more.size(), deck.fitting_sent, deck.sent], [4, 5, 16], "runway run goes on to the fifth fitting one")

func _test_sending(runner: Node) -> void:
	for gap in [16, 12, 10]:
		var course = RrsRunwayCourse.new(_deck(), gap)
		var sam = RrsRunwayRunner.new()
		sam.is_airborne = true
		var sent_on = []
		var most = 0
		for step_number in range(1, 121):
			if Outcome.SENT in _named(course.step(sam)):
				sent_on.append(step_number)
			most = maxi(most, 4 - course.slots.count(null))
		runner.assert_eq(sent_on.slice(0, 3), [14, 14 + gap, 14 + gap * 2], "runway objects come %d steps apart" % gap)
		runner.assert_true(most <= 4, "runway never has more than four objects at gap %d" % gap)
	var bursting = _opened()
	var object = _placed(bursting, Kind.FITTING, 3)
	object.burst_event = 1
	var sam = RrsRunwayRunner.new()
	bursting.step(sam)
	runner.assert_true(Outcome.SENT in _named(bursting.step(sam)), "runway burst does not hold up the next object")

func _test_running(runner: Node) -> void:
	var sam = RrsRunwayRunner.new()
	var events = []
	for ii in 9:
		sam.step(false, false, false)
		events.append(sam.event)
	runner.assert_eq(events, [1, 2, 4, 5, 1, 2, 4, 5, 1], "runway Sam runs on four pictures")
	sam.stumble()
	events = []
	var sounds = []
	for ii in 15:
		sounds.append(sam.step(false, false, false))
		events.append(sam.event)
	runner.assert_eq(events, [3, 4, 6, 1, 3, 4, 6, 1, 3, 4, 6, 1, 2, 4, 5], "runway stumble lasts six passed pictures")
	runner.assert_eq([sounds[0], sounds.count(true)], [true, 1], "runway stumble sounds once, at the first")

func _test_jumping(runner: Node) -> void:
	var sam = RrsRunwayRunner.new()
	sam.step(false, false, true)
	runner.assert_eq([sam.event, sam.is_airborne], [1, false], "runway first step does not jump")
	var events = []
	for ii in 7:
		sam.step(false, false, ii == 0)
		events.append(sam.event)
	runner.assert_eq(events, [8, 9, 10, 11, 12, 13, 1], "runway jump is six steps however short the key")
	events = []
	for ii in 7:
		sam.step(false, false, true)
		events.append(sam.event)
	runner.assert_eq(events, [8, 9, 10, 11, 12, 13, 8], "runway held jump starts again without landing")
	sam = RrsRunwayRunner.new()
	sam.step(false, false, false)
	sam.stumble()
	sam.step(false, false, false)
	sam.step(false, false, true)
	for ii in 6:
		sam.step(false, false, false)
	sam.step(false, false, false)
	runner.assert_eq(sam.event, 2, "runway jump ends a stumble")
	sam.step(false, false, true)
	sam.stumble()
	for ii in 6:
		sam.step(false, false, false)
	runner.assert_eq([sam.step(false, false, false), sam.event], [true, 3], "runway stumble set in the air waits for the ground")

func _test_steering(runner: Node) -> void:
	var sam = RrsRunwayRunner.new()
	var lanes = []
	for keys in [[true, false], [true, false], [true, true], [false, true], [false, true], [false, true], [false, false]]:
		sam.step(keys[0], keys[1], false)
		lanes.append(sam.lane)
	runner.assert_eq(lanes, [0, 0, 0, 1, 2, 2, 2], "runway lanes change one per step and stop at the sides")
	sam.step(false, false, true)
	sam.step(true, false, false)
	runner.assert_eq([sam.lane, sam.is_airborne], [1, true], "runway Sam steers in the air")

func _test_hits(runner: Node) -> void:
	var sam = RrsRunwayRunner.new()
	sam.step(false, false, false)
	var course = _opened()
	_placed(course, Kind.FITTING, 18)
	runner.assert_eq(_named(course.step(sam)), [], "runway no hit before event 20")
	runner.assert_true(Outcome.HIT in _named(course.step(sam)), "runway hit at event 20")
	course = _opened()
	_placed(course, Kind.FITTING, 19, 0)
	runner.assert_true(not Outcome.HIT in _steps(course, sam, 3), "runway no hit in another lane")
	course = _opened()
	_placed(course, Kind.FALL, 19)
	sam.step(false, false, true)
	runner.assert_eq(_named(course.step(sam)), [], "runway jump starting in the step saves him")
	sam = RrsRunwayRunner.new()
	sam.step(false, false, false)
	sam.step(false, false, true)
	for ii in 6:
		sam.step(false, false, false)
	course = _opened()
	_placed(course, Kind.FALL, 19)
	runner.assert_eq(_named(course.step(sam)), [Outcome.FELL], "runway jump ending in the step does not save him")
	var object = RrsRunwayObject.new(Kind.WRONG, 3, 1)
	object.event = 19
	var fall = RrsRunwayObject.new(Kind.FALL, 9, 1)
	runner.assert_eq([object.is_in_front(), fall.is_in_front()], [true, false], "runway objects in front of Sam")
	object.event = 20
	runner.assert_true(not object.is_in_front(), "runway object passes behind Sam at event 20")

func _test_fitting(runner: Node) -> void:
	var sam = RrsRunwayRunner.new()
	sam.step(false, false, false)
	var course = _opened()
	_placed(course, Kind.FITTING, 19)
	var heard = []
	for ii in 4:
		heard.append(_named(course.step(sam)).filter(func(outcome): return outcome != Outcome.SENT))
	runner.assert_eq(heard, [[Outcome.HIT], [], [], [Outcome.FITTED]], "runway fitting shape counts three steps after the hit")
	runner.assert_eq([course.earned, course.slots[3]], [10, null], "runway fitting shape adds ten")
	course = RrsRunwayCourse.new(_deck(), 16)
	sam.lane = 0
	sam.is_airborne = true
	var seen = _steps(course, sam, 50)
	runner.assert_eq([course.earned, course.lives, course.possible() > 0, Outcome.HIT in seen], [0, 3, true, false],
		"runway missed shapes change only what was possible")

func _test_losing(runner: Node) -> void:
	var sam = RrsRunwayRunner.new()
	sam.step(false, false, false)
	var course = _opened()
	var seen = []
	for kind in [Kind.WRONG, Kind.BARRIER, Kind.WRONG]:
		_placed(course, kind, 19)
		seen.append_array(_steps(course, sam, 4).filter(func(outcome): return outcome != Outcome.SENT))
		course._may_send = false
		course.slots.fill(null)
	runner.assert_eq(seen, [Outcome.HIT, Outcome.LIFE_LOST, Outcome.HIT, Outcome.LIFE_LOST,
		Outcome.HIT, Outcome.LIFE_LOST, Outcome.OUT_OF_LIVES], "runway third wrong shape ends the run")
	runner.assert_eq([course.lives, course.is_over, _named(course.step(sam))], [0, true, []], "runway ended run stands still")
	course = _opened()
	_placed(course, Kind.FALL, 19)
	var other = RrsRunwayObject.new(Kind.WRONG, 3, 0)
	other.event = 5
	course.slots[0] = other
	course.slots[3].event = 19
	runner.assert_eq(_named(course.step(sam)), [Outcome.FELL], "runway fall ends the run at once")
	runner.assert_eq([course.lives, course.is_over, other.event], [3, true, 6], "runway fall leaves lives and moves the rest")

func _test_finishing(runner: Node) -> void:
	var course = RrsRunwayCourse.new(_deck(0, 6, _row(0, 0, [])), 10)
	var sam = RrsRunwayRunner.new()
	sam.is_airborne = true
	var last_sent = 0
	var finished_on = 0
	for step_number in range(1, 400):
		var seen = _named(course.step(sam))
		if Outcome.SENT in seen:
			last_sent = step_number
		if Outcome.FINISHED in seen:
			finished_on = step_number
			break
	runner.assert_eq([finished_on - last_sent, course.slots.count(null), course.is_over], [33, 4, true],
		"runway finishes on the step after the last object went")
	runner.assert_eq(_named(course.step(sam)), [], "runway finishes once")
	course = _opened(10, 1)
	course._deck.sent = 1
	course._deck.fitting_sent = 5
	_placed(course, Kind.FALL, 19)
	sam = RrsRunwayRunner.new()
	sam.step(false, false, false)
	var after = _steps(course, sam, 20)
	runner.assert_eq(after, [Outcome.FELL], "runway fallen run never finishes as well")

func _test_bonus(runner: Node) -> void:
	runner.assert_eq([RrsRunwayRules.bonus(50, 50), RrsRunwayRules.bonus(40, 50)], [100, 0], "runway bonus for all of them")
	var sam = RrsRunwayRunner.new()
	sam.step(false, false, false)
	var course = _opened()
	course._deck.fitting_sent = 1
	course._deck.cards.clear()
	_placed(course, Kind.FITTING, 19)
	_steps(course, sam, 3)
	runner.assert_eq(RrsRunwayRules.bonus(course.earned, course.possible()), 0, "runway no bonus with a burst not over")
	course.step(sam)
	runner.assert_eq(RrsRunwayRules.bonus(course.earned, course.possible()), 100, "runway bonus once the burst is over")
	_placed(course, Kind.FALL, 19)
	course.step(sam)
	runner.assert_eq(RrsRunwayRules.bonus(course.earned, course.possible()), 100, "runway bonus also after a fall")
	course = RrsRunwayCourse.new(_deck(), 16)
	_steps(course, sam, 14)
	runner.assert_eq(RrsRunwayRules.bonus(course.earned, course.possible()), 0, "runway no bonus with a shape on its way")

func _test_endings(runner: Node) -> void:
	for case in [[Ending.FALL, 7, 8], [Ending.OUT_OF_LIVES, 12, 13], [Ending.FINISHED, 28, 29]]:
		var ending = RrsRunwayEnding.new(case[0])
		var left_on = 0
		var events = []
		for step_number in range(1, 60):
			ending.step()
			events.append(ending.event)
			if ending.is_over(false, false):
				left_on = step_number
				break
		runner.assert_eq([left_on, ending.event, events[0]], [case[1], case[2], 2], "runway ending %d leaves in time" % case[0])
		runner.assert_true(not case[2] - 1 in events, "runway ending %d passes over the pause" % case[0])
	var finish = RrsRunwayEnding.new(Ending.FINISHED)
	var cues = []
	for step_number in range(1, 29):
		for cue in finish.step():
			cues.append([cue, finish.event])
		if step_number < 27:
			runner.assert_true(not finish.is_over(true, true), "runway skip waits for the last picture, step %d" % step_number)
	runner.assert_eq(cues, [[Cue.LINE, 15], [Cue.TUNE, 17]], "runway finish cues on leaving 14 and 16")
	runner.assert_eq([finish.is_over(true, false), finish.is_over(true, true), finish.is_over(false, false)],
		[false, true, true], "runway finish waits for the tune or a skip")
