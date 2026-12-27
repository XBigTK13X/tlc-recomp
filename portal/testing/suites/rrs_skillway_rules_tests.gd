extends RefCounted

const SEED = 2626
const DEALS = 300
const LONG_PLACE = 25

func run(runner: Node) -> void:
	_test_quota(runner)
	_test_deal(runner)
	_test_exhausted_pile(runner)
	_test_slots_and_positions(runner)
	_test_hit_rectangle(runner)
	_test_reach_rectangle(runner)
	_test_take(runner)
	_test_bonus_points(runner)
	_test_bonus_sheets(runner)
	_test_flight_appearance(runner)
	_test_flight_motion(runner)
	_test_flight_end(runner)
	_test_flight_lost(runner)
	_test_speech_beginner(runner)
	_test_speech_learned(runner)
	_test_speech_idle(runner)
	_test_praise_draw(runner)

func _test_quota(runner: Node) -> void:
	var quotas = [8, 10, 12, 16, 20].map(func(count): return RrsSkillwayRules.quota(count))
	runner.assert_eq(quotas, [3, 3, 4, 5, 6], "skillway quotas")

func _test_deal(runner: Node) -> void:
	var random = RandomNumberGenerator.new()
	random.seed = SEED
	var sizes_ok = true
	var unique_ok = true
	var full_ok = true
	var beyond_quota_ok = true
	for count in range(8, 21):
		for deal_index in DEALS:
			var slots = RrsSkillwayRules.deal(count, random)
			sizes_ok = sizes_ok and slots.size() == count
			var seen = {}
			var fitting = 0
			var wrong = 0
			for tile in slots:
				if tile < 0:
					continue
				unique_ok = unique_ok and not seen.has(tile)
				seen[tile] = true
				if RrsSkillwayRules.fits(tile):
					if count < 20 and fitting >= RrsSkillwayRules.quota(count):
						beyond_quota_ok = beyond_quota_ok and wrong > 5
					fitting += 1
				else:
					wrong += 1
			if count == 20:
				full_ok = full_ok and fitting == 10
	runner.assert_true(sizes_ok, "skillway deal has one entry per slot")
	runner.assert_true(unique_ok, "skillway deal never repeats a tile")
	runner.assert_true(full_ok, "skillway room of 20 has exactly 10 fitting tiles")
	runner.assert_true(beyond_quota_ok, "skillway fitting beyond quota only after more than 5 wrong")
	runner.assert_true(RrsSkillwayRules.fits(0) and RrsSkillwayRules.fits(9), "skillway 0..9 fit")
	runner.assert_true(not RrsSkillwayRules.fits(10) and not RrsSkillwayRules.fits(19), "skillway 10..19 do not fit")

func _test_exhausted_pile(runner: Node) -> void:
	var order = [10, 11, 12, 13, 14, 15, 16, 17, 18, 19]
	order.append_array([0, 1, 2, 3, 4, 5, 6, 7, 8, 9])
	var slots = RrsSkillwayRules.deal_ordered(18, order)
	runner.assert_eq(slots.size(), 18, "skillway forced deal keeps the slot count")
	runner.assert_eq(slots[0], 10, "skillway forced deal takes wrong tiles first")
	var fitting_after_wrong = slots.slice(10).filter(func(tile): return tile >= 0)
	runner.assert_eq(fitting_after_wrong, [0, 1, 2, 3, 4, 5, 6, 7], "skillway forced deal takes fitting after six wrong")
	var starved = RrsSkillwayRules.deal_ordered(18, [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19])
	runner.assert_eq(starved[0], 0, "skillway forced deal first tile")
	runner.assert_true(starved.has(-1), "skillway pile can run out and leave an empty slot")
	runner.assert_eq(starved[starved.size() - 1], -1, "skillway last slot is empty")
	var round = RrsSkillwayRound.new(starved)
	runner.assert_eq(round.possible, RrsSkillwayRules.fitting_count(starved) * 20, "skillway empty slots add no possible points")
	runner.assert_true(not round.is_there(starved.size() - 1), "skillway empty slot holds nothing")

func _test_slots_and_positions(runner: Node) -> void:
	runner.assert_eq(RrsSkillwayRules.slot_of(99), -1, "skillway region below 100 is no tile")
	runner.assert_eq(RrsSkillwayRules.slot_of(500), -1, "skillway region 500 is no tile")
	runner.assert_eq([RrsSkillwayRules.slot_of(103), RrsSkillwayRules.slot_of(204), RrsSkillwayRules.slot_of(302), RrsSkillwayRules.slot_of(401)], [3, 4, 2, 1], "skillway slots")
	var region = Rect2i(100, 200, 80, 60)
	var size = Vector2i(30, 20)
	runner.assert_eq(RrsSkillwayRules.tile_position(101, region, size), Vector2i(125, 240), "skillway centered placing")
	runner.assert_eq(RrsSkillwayRules.tile_position(201, region, size), Vector2i(100, 240), "skillway left placing")
	runner.assert_eq(RrsSkillwayRules.tile_position(301, region, size), Vector2i(150, 240), "skillway right placing")
	runner.assert_eq(RrsSkillwayRules.tile_position(401, region, size), Vector2i(125, 220), "skillway middle placing")
	var odd = Rect2i(10, 20, 11, 11)
	runner.assert_eq(RrsSkillwayRules.tile_position(401, odd, Vector2i(4, 4)), Vector2i(13, 23), "skillway centering of an odd region")
	var above = Rect2i(0, -10, 20, 5)
	runner.assert_eq(RrsSkillwayRules.tile_position(401, above, Vector2i(4, 4)).y, -9, "skillway centering rounds toward zero")
	var far_right = Rect2i(620, 100, 20, 30)
	runner.assert_eq(RrsSkillwayRules.tile_position(301, far_right, Vector2i(30, 10)), Vector2i(606, 120), "skillway hold at 636")
	var far_left = Rect2i(0, 100, 20, 30)
	runner.assert_eq(RrsSkillwayRules.tile_position(101, far_left, Vector2i(30, 10)), Vector2i(4, 120), "skillway hold at 4")
	var too_wide = Rect2i(0, 100, 20, 30)
	runner.assert_eq(RrsSkillwayRules.tile_position(101, too_wide, Vector2i(700, 10)).x, 4, "skillway left is tested last")

func _test_hit_rectangle(runner: Node) -> void:
	var region = Rect2i(0, 0, 100, 100)
	var tile = Rect2i(40, 40, 10, 10)
	runner.assert_eq(RrsSkillwayRules.hit_rectangle(150, region, tile), tile, "skillway tile hit for 100..199")
	runner.assert_eq(RrsSkillwayRules.hit_rectangle(350, region, tile), tile, "skillway tile hit for 300..399")
	runner.assert_eq(RrsSkillwayRules.hit_rectangle(450, region, tile), region, "skillway region hit for 400..499")
	runner.assert_true(RrsSkillwayRules.overlaps(Rect2i(0, 0, 10, 10), Rect2i(9, 9, 10, 10)), "skillway overlap")
	runner.assert_true(not RrsSkillwayRules.overlaps(Rect2i(0, 0, 10, 10), Rect2i(10, 0, 10, 10)), "skillway touching sides miss")
	runner.assert_true(not RrsSkillwayRules.overlaps(Rect2i(0, 0, 10, 10), Rect2i(0, 10, 10, 10)), "skillway touching top and bottom miss")

func _test_reach_rectangle(runner: Node) -> void:
	var sam = Rect2i(100, 200, 40, 80)
	runner.assert_eq(RrsSkillwayRules.reach_rectangle(sam, 0, true, false), Rect2i(100, 200, 20, 80), "skillway reach faces left")
	runner.assert_eq(RrsSkillwayRules.reach_rectangle(sam, 0, false, true), Rect2i(120, 200, 20, 80), "skillway reach faces right")
	runner.assert_eq(RrsSkillwayRules.reach_rectangle(sam, 30, true, false), Rect2i(100, 216, 20, 30), "skillway hanging reach left band")
	runner.assert_eq(RrsSkillwayRules.reach_rectangle(sam, 30, true, true), Rect2i(120, 216, 20, 30), "skillway hanging reach right band")

func _test_take(runner: Node) -> void:
	var round = RrsSkillwayRound.new([0, 10, 11, 1, -1] as Array[int])
	runner.assert_eq(round.possible, 40, "skillway possible is 20 per fitting tile")
	runner.assert_eq(round.take(1), -10, "skillway wrong tile costs 10")
	runner.assert_eq(round.earned, 0, "skillway points never fall below 0")
	runner.assert_eq(round.take(1), 0, "skillway second take gives 0")
	runner.assert_eq(round.take(0), 20, "skillway fitting tile gives 20")
	runner.assert_eq(round.take(0), 0, "skillway fitting tile gone")
	runner.assert_eq(round.take(2), -10, "skillway second wrong tile")
	runner.assert_eq(round.earned, 10, "skillway earned after fitting and wrong")
	runner.assert_eq(round.take(4), 0, "skillway empty slot gives 0")
	runner.assert_eq(round.take(9), 0, "skillway slot outside gives 0")
	runner.assert_eq(round.wrong_count, 2, "skillway wrong count")
	runner.assert_true(not round.is_there(0) and round.is_there(3), "skillway taken tile gone, other stays")

func _test_bonus_points(runner: Node) -> void:
	var clean = RrsSkillwayRound.new([0, 1, 10] as Array[int])
	clean.take(0)
	clean.take(1)
	runner.assert_eq(clean.bonus(), 200, "skillway bonus when every fitting tile is taken")
	clean.catch_bonus()
	runner.assert_eq(clean.bonus(), 200, "skillway caught pieces change nothing")
	runner.assert_eq([clean.earned, clean.possible], [140, 140], "skillway piece adds to both")
	var missed = RrsSkillwayRound.new([0, 1, 10] as Array[int])
	missed.take(0)
	runner.assert_eq(missed.bonus(), 0, "skillway no bonus with one missed")
	var wrong_first = RrsSkillwayRound.new([0, 10] as Array[int])
	wrong_first.take(1)
	wrong_first.take(0)
	runner.assert_eq(wrong_first.bonus(), 0, "skillway no bonus with a wrong tile at 0 points")
	var wrong_later = RrsSkillwayRound.new([0, 10] as Array[int])
	wrong_later.take(0)
	wrong_later.take(1)
	runner.assert_eq(wrong_later.bonus(), 0, "skillway no bonus with a wrong tile later")
	var nothing = RrsSkillwayRound.new([10, 11] as Array[int])
	runner.assert_eq(nothing.bonus(), 200, "skillway possible 0 gives the bonus")
	nothing.take(0)
	runner.assert_eq(nothing.bonus(), 0, "skillway possible 0 with a wrong tile gives none")

func _test_bonus_sheets(runner: Node) -> void:
	var sheets = range(10).map(func(place): return RrsSkillwayRules.bonus_sheet_index(place))
	runner.assert_eq(sheets, [0, 0, 1, 1, 2, 2, 3, 3, 4, 4], "skillway bonus sheets for places 0..9")
	runner.assert_eq(RrsSkillwayRules.bonus_sheet_index(LONG_PLACE), 2, "skillway bonus sheet repeats per ten")
	runner.assert_eq([RrsSkillwayRules.bonus_catches(0), RrsSkillwayRules.bonus_catches(9), RrsSkillwayRules.bonus_catches(10), RrsSkillwayRules.bonus_catches(19), RrsSkillwayRules.bonus_catches(20), RrsSkillwayRules.bonus_catches(29)], [0, 0, 1, 1, 2, 2], "skillway bonus catches per part")

func _flight(place: int) -> RrsSkillwayBonusFlight:
	return RrsSkillwayBonusFlight.new(place, 40, 6, 3)

func _run_steps(flight: RrsSkillwayBonusFlight, count: int) -> Array:
	var sounds: Array = []
	for step_index in count:
		sounds.append_array(flight.step())
	return sounds

func _test_flight_appearance(runner: Node) -> void:
	var flight = _flight(10)
	_run_steps(flight, 100)
	runner.assert_true(not flight.is_visible(), "skillway piece waits for a change of picture")
	flight.change_picture()
	var sounds = flight.step()
	runner.assert_eq(sounds, ["appear"], "skillway piece appears with a sound once time is up")
	runner.assert_eq([flight.position, flight.event], [Vector2i(290, 100), 1], "skillway piece starts at its place")
	var early = _flight(10)
	early.change_picture()
	_run_steps(early, 60)
	runner.assert_true(not early.is_visible(), "skillway piece waits 5 s after entering")
	_run_steps(early, 5)
	runner.assert_true(early.is_visible(), "skillway piece appears after 5083 ms")
	var never = _flight(0)
	never.change_picture()
	_run_steps(never, 2000)
	runner.assert_true(not never.is_visible(), "skillway piece never appears at place 0")

func _test_flight_motion(runner: Node) -> void:
	var flight = _flight(10)
	flight.change_picture()
	_run_steps(flight, 62)
	runner.assert_true(flight.phase == RrsSkillwayBonusFlight.Phase.STANDING, "skillway piece stands during the first part")
	var start = flight.position
	_run_steps(flight, 4)
	runner.assert_eq(flight.position, start, "skillway piece stands still at first")
	_run_steps(flight, 2)
	runner.assert_true(flight.phase == RrsSkillwayBonusFlight.Phase.FLYING, "skillway piece flies after the first part")
	var low = 1000
	var high = -1000
	var turned_left = false
	var turned_right = false
	var wait_seen = false
	var previous_y = flight.position.y
	var still = 0
	var longest_still = 0
	var stays_inside = true
	for step_index in 400:
		flight.step()
		if flight.phase != RrsSkillwayBonusFlight.Phase.FLYING:
			break
		low = mini(low, flight.position.y)
		high = maxi(high, flight.position.y)
		turned_left = turned_left or flight.mirrored
		turned_right = turned_right or (turned_left and not flight.mirrored)
		stays_inside = stays_inside and flight.position.x >= 0 and flight.position.x + 40 <= 640
		if flight.position.y == previous_y:
			still += 1
			longest_still = maxi(longest_still, still)
		else:
			still = 0
		previous_y = flight.position.y
	runner.assert_true(stays_inside, "skillway piece stays on screen")
	runner.assert_true(low >= 36 and high <= 204, "skillway piece keeps y between 36 and 204")
	runner.assert_true(low <= 39 and high >= 201, "skillway piece reaches both limits")
	runner.assert_true(turned_left and turned_right, "skillway piece turns at both sides")
	runner.assert_eq(longest_still, 8, "skillway piece waits 8 steps at each limit")

func _test_flight_end(runner: Node) -> void:
	var flight = _flight(10)
	flight.change_picture()
	_run_steps(flight, 62)
	var appeared_at = flight.time - RrsSkillwayBonusFlight.STEP_MILLISECONDS
	var left_sounds: Array = []
	var guard = 0
	while flight.phase != RrsSkillwayBonusFlight.Phase.ENDING and guard < 1000:
		left_sounds.append_array(flight.step())
		guard += 1
	runner.assert_eq(left_sounds, ["leave"], "skillway piece sounds when it goes")
	runner.assert_true(flight.time - appeared_at >= 30000, "skillway piece stays 30 s")
	_run_steps(flight, 4)
	runner.assert_true(not flight.is_visible(), "skillway piece is gone after the rest of its track")
	runner.assert_eq(flight.catches_left, 1, "skillway flying off uses no chance")
	var later = 0
	while not flight.is_visible() and later < 1000:
		flight.step()
		later += 1
	runner.assert_true(later >= 360 and later <= 366, "skillway next piece comes 30 s later")

func _test_flight_lost(runner: Node) -> void:
	var flight = _flight(20)
	flight.change_picture()
	_run_steps(flight, 70)
	_run_steps(flight, 20)
	runner.assert_true(flight.is_visible(), "skillway piece is flying")
	flight.change_picture()
	runner.assert_true(not flight.is_visible(), "skillway change of picture removes the piece")
	runner.assert_eq(flight.catches_left, 2, "skillway lost piece keeps its chance")
	_run_steps(flight, 300)
	runner.assert_true(not flight.is_visible(), "skillway next piece waits 30 s after a loss")
	_run_steps(flight, 100)
	runner.assert_true(flight.is_visible(), "skillway next piece comes")
	runner.assert_true(flight.catch_piece(), "skillway piece can be caught")
	runner.assert_eq(flight.catches_left, 1, "skillway catch uses a chance")
	runner.assert_true(not flight.is_visible(), "skillway caught piece is gone at once")
	runner.assert_true(not flight.catch_piece(), "skillway nothing to catch when gone")

func _test_speech_beginner(runner: Node) -> void:
	var speech = RrsSkillwaySpeech.new(4, 11, {})
	runner.assert_eq(speech.next(), [{"rule": 0}], "skillway first line is a rule line")
	runner.assert_eq(speech.next(), [{"how_to": 0}, {"how_to": 1}], "skillway beginner hears lines 1 and 2 together")
	runner.assert_eq(speech.next(), [{"rule": 1}], "skillway rule line follows")
	runner.assert_eq(speech.next(), [{"how_to": 2}], "skillway how-to line 3 follows")
	for rule_index in 4:
		speech.next()
	var wrapping = RrsSkillwaySpeech.new(3, 11, {})
	var rules = []
	for turn_index in 12:
		var lines = wrapping.next()
		if lines[0].has("rule"):
			rules.append(lines[0]["rule"])
	runner.assert_eq(rules.slice(0, 6), [0, 1, 2, 0, 1, 2], "skillway rule lines go round")

func _test_speech_learned(runner: Node) -> void:
	var reached = RrsSkillwaySpeech.new(4, 11, {})
	reached.learn_reach()
	reached.next()
	runner.assert_eq(reached.next(), [{"how_to": 1}], "skillway line 1 passed over when Space was used")
	var walked = RrsSkillwaySpeech.new(4, 11, {})
	walked.learn_picture()
	walked.next()
	runner.assert_eq(walked.next(), [{"how_to": 0}], "skillway walking learned says line 1 alone")
	runner.assert_eq(walked.next(), [{"how_to": 2}], "skillway another how-to line follows instead of a rule line")
	runner.assert_eq(walked.next(), [{"rule": 1}], "skillway rule line returns after that")
	var both = RrsSkillwaySpeech.new(4, 11, {})
	both.learn_picture()
	both.learn_reach()
	both.next()
	runner.assert_eq(both.next(), [{"how_to": 2}], "skillway everything learned starts at line 3")
	var single_lesson = RrsSkillwaySpeech.new(4, 11, {})
	single_lesson.learn_left()
	single_lesson.learn_right()
	single_lesson.next()
	runner.assert_eq(single_lesson.next(), [{"how_to": 0}, {"how_to": 1}], "skillway walking needs left, right, and up")

func _test_speech_idle(runner: Node) -> void:
	var memory = {}
	var speech = RrsSkillwaySpeech.new(4, 11, memory)
	runner.assert_eq(speech.idle_milliseconds(), 10000, "skillway idle is 10 s while short wait is set")
	speech.next()
	speech.next()
	runner.assert_eq(speech.idle_milliseconds(), 60000, "skillway idle is 60 s after lines 1 and 2")
	var next_room = RrsSkillwaySpeech.new(4, 11, memory)
	runner.assert_eq(next_room.idle_milliseconds(), 10000, "skillway a room opening while something is unlearned sets short wait")
	runner.assert_eq(next_room.next(), [{"rule": 0}], "skillway rule lines start anew")
	var learned = {}
	var teacher = RrsSkillwaySpeech.new(4, 11, learned)
	teacher.next()
	teacher.next()
	teacher.learn_picture()
	teacher.learn_reach()
	teacher.next()
	teacher.next()
	var third_room = RrsSkillwaySpeech.new(4, 11, learned)
	runner.assert_eq(third_room.idle_milliseconds(), 60000, "skillway memory outlives the room")
	third_room.next()
	runner.assert_eq(third_room.next(), [{"how_to": 3}], "skillway how-to position outlives the room")

func _test_praise_draw(runner: Node) -> void:
	var random = RandomNumberGenerator.new()
	random.seed = SEED
	var last = -1
	var repeated = false
	var seen = {}
	for draw_index in 2000:
		var drawn = RrsSkillwaySpeech.other_draw(5, last, random)
		repeated = repeated or drawn == last
		seen[drawn] = true
		last = drawn
	runner.assert_true(not repeated, "skillway praise never repeats the entry")
	runner.assert_eq(seen.size(), 5, "skillway praise uses all five entries")
