extends RefCounted

const Placing = RrsEmailLetter.Placing
const Verdict = RrsEmailLetter.Verdict

const EMPTY = RrsEmailLetter.EMPTY
const LEFT = RrsEmailLetter.LEFT
const RIGHT = RrsEmailLetter.RIGHT
const LEFT_FIRST = 20
const RIGHT_FIRST = 40
const BLANK_SIDES = [LEFT, RIGHT, LEFT, LEFT, RIGHT, RIGHT]
const ACCEPTED = [[20], [41, 42], [22], [23], [44, 45], [45]]
const SENSIBLE = [20, 41, 22, 23, 45, 45]

func run(runner: Node) -> void:
	_test_level(runner)
	_test_letter_edge(runner)
	_test_nearest_blank(runner)
	_test_tray_turns(runner)
	_test_placing(runner)
	_test_swapping(runner)
	_test_lifting(runner)
	_test_return_to_tray(runner)
	_test_send(runner)
	_test_points(runner)
	_test_reminder(runner)
	_test_keeping(runner)
	_test_entry_counter(runner)
	_test_flight_steps(runner)

func _level_row() -> Dictionary:
	return {
		"word_count": 6.0,
		"trays": [{"first_event": float(LEFT_FIRST)}, {"first_event": float(RIGHT_FIRST)}],
		"blank_sides": BLANK_SIDES.duplicate(),
		"accepted": ACCEPTED.map(func(events): return events.map(func(event): return float(event))),
	}

func _letter(events: Array = []) -> RrsEmailLetter:
	var letter = RrsEmailLetter.create(_level_row())
	for ii in events.size():
		letter.place(ii, BLANK_SIDES[ii], events[ii])
	return letter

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

func _test_tray_turns(runner: Node) -> void:
	var letter = _letter()
	var left_words = [letter.words[LEFT]]
	for ii in 2:
		letter.turn(LEFT)
		left_words.append(letter.words[LEFT])
	runner.assert_eq(left_words, [0, 5, 4], "the left tray turns back and round")
	var right_words = [letter.words[RIGHT]]
	for ii in 6:
		letter.turn(RIGHT)
		right_words.append(letter.words[RIGHT])
	runner.assert_eq(right_words, [0, 1, 2, 3, 4, 5, 0], "the right tray turns on and round")
	runner.assert_eq([letter.event_of(LEFT), letter.event_of(RIGHT)], [LEFT_FIRST + 4, RIGHT_FIRST], "a tray event adds its first event")

func _test_placing(runner: Node) -> void:
	var letter = _letter()
	runner.assert_eq(letter.place(0, RIGHT, RIGHT_FIRST), Placing.WRONG, "the other tray does not fit")
	runner.assert_eq([letter.mistakes, letter.blanks[0], letter.filled_count()], [1, EMPTY, 0], "a wrong drop only counts a mistake")
	runner.assert_eq(letter.place(0, LEFT, LEFT_FIRST + 3), Placing.PLACED, "any word of the right tray fits")
	runner.assert_eq([letter.mistakes, letter.blanks[0], letter.side_of(1)], [1, LEFT_FIRST + 3, RIGHT], "the blank holds the word")

func _test_swapping(runner: Node) -> void:
	var letter = _letter([LEFT_FIRST + 1])
	runner.assert_eq(letter.place(0, LEFT, LEFT_FIRST + 2), Placing.SWAPPED, "another word swaps")
	runner.assert_eq([letter.replaced, letter.blanks[0]], [LEFT_FIRST + 1, LEFT_FIRST + 2], "the old word is handed back")
	runner.assert_eq(letter.place(0, LEFT, LEFT_FIRST + 2), Placing.PLACED, "the same word is only placed")
	runner.assert_eq([letter.replaced, letter.mistakes], [EMPTY, 0], "the same word hands nothing back")

func _test_lifting(runner: Node) -> void:
	var letter = _letter([LEFT_FIRST + 1])
	runner.assert_eq([letter.lift(0), letter.blanks[0]], [LEFT_FIRST + 1, EMPTY], "lifting empties the blank")
	runner.assert_eq(letter.lift(0), EMPTY, "an empty blank gives nothing")

func _test_return_to_tray(runner: Node) -> void:
	var letter = _letter()
	letter.return_to_tray(RIGHT, RIGHT_FIRST + 5)
	runner.assert_eq(letter.event_of(RIGHT), RIGHT_FIRST + 5, "the tray shows the returned word")
	letter.turn(RIGHT)
	runner.assert_eq(letter.event_of(RIGHT), RIGHT_FIRST, "turning goes on from the returned word")

func _test_send(runner: Node) -> void:
	var short_letter = _letter(SENSIBLE.slice(0, 5))
	runner.assert_eq([short_letter.send(), short_letter.was_sent], [Verdict.INCOMPLETE, false], "five words are not sent")
	var odd_letter = _letter([20, 41, 23, 23, 45, 45])
	runner.assert_eq([odd_letter.send(), odd_letter.was_sent], [Verdict.ODD, true], "one word not accepted makes an odd letter")
	var sensible_letter = _letter(SENSIBLE)
	runner.assert_eq([sensible_letter.send(), sensible_letter.was_sent], [Verdict.SENSIBLE, true], "accepted words make sense")

func _test_points(runner: Node) -> void:
	var letter = _letter()
	var earned = [letter.earned()]
	for ii in SENSIBLE.size():
		letter.place(ii, BLANK_SIDES[ii], SENSIBLE[ii])
		earned.append(letter.earned())
	runner.assert_eq(earned, [0, 50, 100, 150, 200, 250, 300], "each filled blank earns 50")
	runner.assert_eq(letter.possible(), 300, "the letter is worth 300")
	runner.assert_eq([RrsEmailRules.bonus(0), RrsEmailRules.bonus(1)], [200, 0], "the bonus needs a visit without mistakes")

func _test_reminder(runner: Node) -> void:
	runner.assert_true(not _letter(SENSIBLE.slice(0, 5)).asks_before_leaving(), "a letter with a gap leaves at once")
	var sent_letter = _letter(SENSIBLE)
	sent_letter.send()
	runner.assert_true(not sent_letter.asks_before_leaving(), "a sent letter leaves at once")
	var letter = _letter(SENSIBLE)
	var answers = [letter.asks_before_leaving(), letter.was_reminded, letter.asks_before_leaving()]
	runner.assert_eq(answers, [true, true, false], "a full unsent letter is reminded once")

func _test_keeping(runner: Node) -> void:
	var letter = _letter([LEFT_FIRST + 1, RIGHT_FIRST + 1])
	letter.place(2, RIGHT, RIGHT_FIRST)
	letter.turn(RIGHT)
	var stored = letter.to_store()
	var kept = [LEFT_FIRST + 1, RIGHT_FIRST + 1, EMPTY, EMPTY, EMPTY, EMPTY]
	letter.lift(0)
	runner.assert_eq(stored["blanks"], kept, "the stored blanks are a copy")
	var restored = RrsEmailLetter.restore(_level_row(), JSON.parse_string(JSON.stringify(stored)))
	runner.assert_eq(Array(restored.blanks), kept, "restoring gives the same blanks")
	var fresh = [restored.mistakes, restored.was_sent, restored.was_reminded, restored.words[LEFT], restored.words[RIGHT]]
	runner.assert_eq(fresh, [0, false, false, 0, 0], "a restored letter starts a new visit")
	var refused = [
		null,
		{},
		{"blanks": kept.slice(0, 5)},
		{"blanks": kept + [EMPTY]},
		{"blanks": [RIGHT_FIRST] + kept.slice(1)},
		{"blanks": [LEFT_FIRST + 6] + kept.slice(1)},
		{"blanks": ["20"] + kept.slice(1)},
	].map(func(data): return RrsEmailLetter.restore(_level_row(), data) == null)
	runner.assert_true(not refused.has(false), "stored data that does not fit is refused")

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
