extends RefCounted

const Outcome = RrfMissingNotesRules.Outcome
const GAP = RrfMissingNotesRules.GAP
const NO_PLACE = RrfMissingNotesRules.NO_PLACE

const SEED = 62
const DEALS = 300
const TUNES = 10
const LENGTHS = [3, 4, 5, 6, 7]
const HELD_BACK = 2

func run(runner: Node) -> void:
	_test_tunes(runner)
	_test_row(runner)
	_test_gaps(runner)
	_test_press(runner)
	_test_current(runner)
	_test_phrases(runner)
	_test_frames(runner)
	_test_playing(runner)
	_test_openings(runner)
	_test_tune_complete(runner)
	_test_lines(runner)

func _table(length: int = 0) -> Dictionary:
	var tunes: Array = []
	for tune in TUNES:
		var phrases: Array = []
		for phrase in 4:
			var size: int = length if length > 0 else LENGTHS[(tune + phrase) % LENGTHS.size()]
			phrases.append(range(size).map(func(index): return (tune + phrase + index) % 8))
		tunes.append({"phrases": phrases, "title": "title%d" % tune, "song": "song%d" % tune})
	return {
		"tunes": tunes, "first_visit": ["hello", "welcome"], "greetings": _ids("greeting", 4),
		"tune_openings": _ids("tune", 7), "held_back_opening": HELD_BACK, "phrase_openings": _ids("phrase", 5),
		"wrong": _ids("wrong", 7), "praise": _ids("praise", 12), "round_remarks": _ids("remark", 8),
		"round_answers": _ids("answer", 8), "round_gestures": _ids("nod", 8), "closing_gesture": "bow",
		"note_gestures": range(8).map(func(note): return str(900 + note)), "help": _ids("help", 3),
		"idle": _ids("idle", 3),
	}

func _ids(prefix: String, count: int) -> Array:
	return range(count).map(func(index): return prefix + str(index))

func _random_pick(seed_value: int) -> RrfRandomPick:
	var random_pick = RrfRandomPick.new()
	random_pick.random.seed = seed_value
	return random_pick

func _rules(length: int = 0, seed_value: int = SEED) -> RrfMissingNotesRules:
	return RrfMissingNotesRules.create(_table(length), _random_pick(seed_value))

func _speeches(seed_value: int = SEED) -> RrfMissingNotesSpeeches:
	return RrfMissingNotesSpeeches.create(_table(), _random_pick(seed_value))

func _clips(speech: Array[Dictionary]) -> Array:
	return speech.map(func(line): return line["clip"])

func _speakers(speech: Array[Dictionary]) -> Array:
	return speech.map(func(line): return line["speaker"])

func _test_tunes(runner: Node) -> void:
	var rules = _rules()
	var tunes: Array = []
	var is_steady = true
	for ii in DEALS:
		rules.deal(1)
		if rules.phrase() == 0:
			is_steady = is_steady and not tunes.slice(maxi(0, tunes.size() - 4)).has(rules.tune())
			tunes.append(rules.tune())
		is_steady = is_steady and rules.tune() == tunes.back() and rules.phrase() == ii % 4
		rules.finish_phrase()
	runner.assert_true(is_steady and tunes.size() == int(DEALS / 4.0), "a tune lasts four phrases and is none of the last four")
	var seen: Dictionary = {}
	for tune in tunes:
		seen[tune] = true
	runner.assert_true(seen.size() == TUNES, "every tune comes " + str(seen.size()))

func _test_row(runner: Node) -> void:
	var rules = _rules()
	var is_sound = true
	for ii in DEALS:
		rules.deal(1 + ii % 3)
		var phrase_notes: Array = _table().tunes[rules.tune()]["phrases"][rules.phrase()]
		var notes = rules.notes()
		var shown = rules.shown()
		is_sound = is_sound and Array(notes) == phrase_notes + phrase_notes and shown.size() == notes.size()
		for place in notes.size():
			is_sound = is_sound and (shown[place] == GAP or shown[place] == notes[place])
		rules.finish_phrase()
	runner.assert_true(is_sound, "the row is the phrase twice and differs only in the gaps")

func _test_gaps(runner: Node) -> void:
	var expected = {1: [0, 2], 2: [1, 1], 3: [1, 2]}
	for level in expected:
		for length in [3, 7]:
			var rules = _rules(length)
			var is_counted = true
			var is_twin_shown = true
			var places: Dictionary = {}
			for ii in DEALS:
				rules.deal(level)
				var shown = rules.shown()
				var counts = [0, 0]
				for place in shown.size():
					if shown[place] != GAP:
						continue
					counts[0 if place < length else 1] += 1
					places[place] = true
					is_twin_shown = is_twin_shown and shown[(place + length) % shown.size()] != GAP
				is_counted = is_counted and counts == expected[level]
			var reachable = length if level == 1 else 2 * length
			var label = "level %d, %d notes" % [level, length]
			runner.assert_true(is_counted and places.size() == reachable, "gaps by half at " + label)
			runner.assert_true(is_twin_shown, "the twin of every gap is shown at " + label)

func _test_press(runner: Node) -> void:
	var rules = _rules(3)
	rules.deal(3)
	rules.begin()
	var notes = rules.notes()
	var shown = rules.shown()
	var is_right = true
	for place in notes.size() - 1:
		is_right = is_right and rules.press(notes[place]) and rules.current() == place
		is_right = is_right and rules.resolve() == Outcome.RIGHT and rules.current() == place + 1
	runner.assert_true(is_right and shown.has(GAP), "right keys go on, a gap by its true note")
	runner.assert_true(rules.press(notes[notes.size() - 1]), "the last key is right")
	runner.assert_true(rules.resolve() == Outcome.COMPLETE and rules.current() == NO_PLACE, "the last place completes")
	var is_reset = true
	for wrong_place in notes.size():
		rules.begin()
		for place in wrong_place:
			rules.press(notes[place])
			rules.resolve()
		var wrong_key = (notes[wrong_place] + 1) % RrfMissingNotesRules.KEY_COUNT
		is_reset = is_reset and not rules.press(wrong_key) and rules.current() == wrong_place
		is_reset = is_reset and rules.resolve() == Outcome.WRONG and rules.current() == 0
	runner.assert_true(is_reset, "a wrong key goes back to the first place from any place")

func _test_current(runner: Node) -> void:
	var rules = _rules()
	rules.deal(1)
	runner.assert_true(rules.current() == NO_PLACE, "a dealt row has no place")
	rules.begin()
	var steps = rules.playing_steps()
	rules.playing_length()
	rules.notes()
	rules.shown()
	rules.finish_phrase()
	runner.assert_true(rules.current() == 0 and not steps.is_empty(), "begin sets the first place and it stays")
	rules.deal(1)
	runner.assert_true(rules.current() == NO_PLACE, "a new deal leaves no place")

func _test_phrases(runner: Node) -> void:
	var rules = _rules()
	var finished: Array = []
	for ii in 8:
		rules.deal(1)
		finished.append(rules.finish_phrase())
	runner.assert_true(finished == [false, false, false, true, false, false, false, true], "the fourth phrase ends a tune")
	rules.deal(1)
	runner.assert_true(rules.phrase() == 0, "the next tune starts at the first phrase")

func _test_frames(runner: Node) -> void:
	var frames = range(6).map(func(place): return RrfMissingNotesRules.place_frame(place, 3))
	runner.assert_true(frames == [0, 1, 2, 4, 5, 6], "one frame is skipped between the halves " + str(frames))
	runner.assert_true(RrfMissingNotesRules.note_frame(GAP) == 0 and RrfMissingNotesRules.note_frame(7) == 8, "note frames")

func _test_playing(runner: Node) -> void:
	var rules = _rules(3)
	rules.deal(1)
	var expected: Array = [{"tick": 0, "place": NO_PLACE}]
	var ticks = [1, 12, 23, 43, 54, 65]
	for place in ticks.size():
		expected.append({"tick": ticks[place], "place": place})
		expected.append({"tick": ticks[place] + 10, "place": NO_PLACE})
	runner.assert_true(Array(rules.playing_steps()) == expected, "playing steps of three notes")
	runner.assert_true(rules.playing_length() == 75, "playing length of three notes")
	var longest = _rules(7)
	longest.deal(1)
	var last_tick: int = longest.playing_steps().back()["tick"]
	runner.assert_true(longest.playing_length() == 163 and last_tick == 163, "playing length of seven notes")

func _test_openings(runner: Node) -> void:
	runner.assert_true(_clips(_speeches().greeting(true)) == ["hello", "welcome"], "the first visit greeting")
	runner.assert_true(_speakers(_speeches().greeting(true)) == ["pierre", "mat"], "who greets first")
	var greetings: Dictionary = {}
	var speeches = _speeches()
	for ii in DEALS:
		var speech = speeches.greeting(false)
		greetings[speech[0]["clip"]] = speech.size()
	runner.assert_true(greetings.keys().size() == 4 and greetings.values().count(1) == 4, "four later greetings")
	var held_back = "tune%d" % HELD_BACK
	var is_held = true
	for ii in DEALS:
		is_held = is_held and _speeches(ii).opening(0)[0]["clip"] != held_back
	runner.assert_true(is_held, "the held back opening never opens the first tune")
	var later: Dictionary = {}
	var others: Dictionary = {}
	speeches = _speeches()
	for ii in DEALS:
		later[speeches.opening(0)[0]["clip"]] = true
		others[speeches.opening(1 + ii % 3)[0]["clip"]] = true
	runner.assert_true(later.size() == 7 and later.has(held_back), "later tunes may use every opening")
	runner.assert_true(others.size() == 5 and others.keys().all(func(clip): return clip.begins_with("phrase")), "phrase openings")

func _test_tune_complete(runner: Node) -> void:
	for rounds in [0, 7]:
		var speech = _speeches().tune_complete(3, rounds)
		var expected = ["title3", "remark%d" % rounds, "song3", "bow", "answer%d" % rounds, "nod%d" % rounds]
		runner.assert_true(_clips(speech) == expected, "the tune speech at %d rounds " % rounds + str(_clips(speech)))
		runner.assert_true(_speakers(speech) == ["mat", "mat", "mat", "mat", "pierre", "pierre"], "its speakers")
	var speeches = _speeches()
	var numbers: Dictionary = {}
	var is_matched = true
	for ii in DEALS:
		var clips = _clips(speeches.tune_complete(ii % TUNES, 8 + ii % 3))
		var number: String = clips[1].trim_prefix("remark")
		numbers[number] = true
		is_matched = is_matched and clips[4] == "answer" + number and clips[5] == "nod" + number
	runner.assert_true(is_matched and numbers.size() == 8, "from eight rounds on one draw picks all three")

func _test_lines(runner: Node) -> void:
	var speeches = _speeches()
	for level in [1, 2, 3]:
		var help = speeches.help(level)
		runner.assert_true(_clips(help) == ["help%d" % (level - 1)] and _speakers(help) == ["mat"], "help at level %d" % level)
	var seen: Dictionary = {}
	for ii in DEALS:
		for speech in [speeches.idle(), speeches.wrong(), speeches.praise()]:
			seen["%s %s" % [speech[0]["speaker"], speech[0]["clip"]]] = true
	var expected: Array = _ids("mat idle", 3) + _ids("pierre wrong", 7) + _ids("pierre praise", 12)
	runner.assert_true(seen.size() == expected.size() and expected.all(func(line): return seen.has(line)), "every line comes")
	var gestures = range(8).map(func(note): return speeches.note_gesture(note))
	runner.assert_true(gestures == range(900, 908), "a gesture for every note")
