extends RefCounted

const SEED = 3030
const ROUNDS = 400
const PICKS = 600
const PART_NAMES = ["who_what", "did_what", "where", "when", "how", "why"]
const LONG_LIST = 40
const BOUNDARY_LIST = 35
const SHORT_LIST = 2
const STORY_COUNT = 3

func run(runner: Node) -> void:
	_test_create(runner)
	_test_new_round(runner)
	_test_all_parts_used(runner)
	_test_parts_omitted(runner)
	_test_next_phrase(runner)
	_test_long_list_history(runner)
	_test_short_list_repeats(runner)
	_test_history_ring(runner)
	_test_right_first_try(runner)
	_test_right_after_wrong(runner)
	_test_first_wrong(runner)
	_test_second_wrong(runner)
	_test_third_wrong(runner)
	_test_same_wrong_desk(runner)
	_test_selected_desk(runner)
	_test_ignored(runner)
	_test_move_selection(runner)
	_test_round_complete(runner)
	_test_feedback_clips(runner)
	_test_pick_story(runner)
	_test_right_voice_variant(runner)
	_test_next_level(runner)
	_test_deadline_count(runner)
	_test_intro_variant(runner)
	_test_deadline_variants(runner)
	_test_movie_sound_base(runner)
	_test_token_slide(runner)
	_test_determinism(runner)
	_test_empty_part(runner)

func _words(list_size: int) -> Rr3Words:
	var levels: Array = []
	var stories: Array = []
	for level in Rr3ScoopRules.PART_COUNTS.size():
		var parts: Array = []
		for part_index in Rr3ScoopRules.PART_COUNTS[level]:
			var phrases: Array = []
			for ii in list_size:
				phrases.append({"text": "zib %d %d %d" % [level, part_index, ii], "sound_id": level * 1000 + part_index * 100 + ii})
			parts.append({"part": PART_NAMES[part_index], "phrases": phrases})
		levels.append({"sound_container": "BLORP", "parts": parts})
		var level_stories: Array = []
		for ii in STORY_COUNT:
			level_stories.append({"text_id": level * 10 + ii + 1, "text": "Quib."})
		stories.append(level_stories)
	return Rr3Words.create({"scoop_levels": levels, "scoop_stories": stories})

func _rules(level: int, list_size: int = LONG_LIST, seed_value: int = SEED) -> Rr3ScoopRules:
	var rng = RandomNumberGenerator.new()
	rng.seed = seed_value
	return Rr3ScoopRules.create(level, _words(list_size), rng)

func _started(level: int = 0) -> Rr3ScoopRules:
	var rules = _rules(level)
	rules.new_round()
	rules.next_phrase()
	return rules

func _wrong_desk(rules: Rr3ScoopRules, offset: int = 1) -> int:
	return (rules.phrase.desk + offset) % Rr3ScoopRules.DESK_COUNT

func _test_create(runner: Node) -> void:
	var passed = true
	for level in 4:
		var rules = _rules(level, SHORT_LIST)
		var seen: Dictionary = {}
		for ii in ROUNDS:
			rules.new_round()
			var phrase = rules.next_phrase()
			seen[phrase.part_index] = true
			passed = passed and phrase.text.begins_with("zib %d %d " % [level, phrase.part_index])
		passed = passed and rules.level == level and seen.size() == Rr3ScoopRules.PART_COUNTS[level]
	runner.assert_true(passed, "Scoop rules take the part count and phrase lists of the level")

func _test_new_round(runner: Node) -> void:
	var rules = _started(3)
	rules.choose(rules.phrase.desk)
	rules.move_selection(2)
	rules.next_phrase()
	rules.choose(_wrong_desk(rules))
	var parts = rules.new_round()
	var distinct: Dictionary = {}
	for part_index in parts:
		distinct[part_index] = part_index >= 0 and part_index < 6
	var reset = rules.points == 0 and rules.selected_desk == 0 and rules.wrong_count == 0 and rules.phrase == null
	runner.assert_true(reset and parts == rules.desk_parts and distinct.size() == 4 and not distinct.values().has(false), "a new Scoop round draws four distinct parts and resets the round")

func _test_all_parts_used(runner: Node) -> void:
	var passed = true
	for level in 2:
		var rules = _rules(level)
		var placements: Dictionary = {}
		for ii in ROUNDS:
			var parts = rules.new_round()
			for desk in parts.size():
				placements[Vector2i(parts[desk], desk)] = true
			var sorted_parts = parts.duplicate()
			sorted_parts.sort()
			passed = passed and sorted_parts == [0, 1, 2, 3]
		passed = passed and placements.size() == 16
	runner.assert_true(passed, "levels 0 and 1 use all four parts on every desk")

func _test_parts_omitted(runner: Node) -> void:
	var passed = true
	for level in [2, 3]:
		var rules = _rules(level)
		var seen: Dictionary = {}
		for ii in ROUNDS:
			var parts = rules.new_round()
			var round_parts: Dictionary = {}
			for part_index in parts:
				round_parts[part_index] = true
				seen[part_index] = true
			passed = passed and Rr3ScoopRules.PART_COUNTS[level] - round_parts.size() == level - 1
		passed = passed and seen.size() == Rr3ScoopRules.PART_COUNTS[level]
	runner.assert_true(passed, "levels 2 and 3 omit one and two parts and use every part over time")

func _test_next_phrase(runner: Node) -> void:
	var rules = _rules(2)
	rules.new_round()
	var desks: Dictionary = {}
	var passed = true
	for ii in ROUNDS:
		rules.choose(_wrong_desk(rules) if rules.phrase != null else 0)
		var phrase = rules.next_phrase()
		desks[phrase.desk] = true
		var expected_text = "zib 2 %d %d" % [phrase.part_index, phrase.phrase_index]
		passed = passed and phrase == rules.phrase and rules.wrong_count == 0 and phrase.part_index == rules.desk_parts[phrase.desk]
		passed = passed and phrase.part == PART_NAMES[phrase.part_index] and phrase.text == expected_text
		passed = passed and phrase.sound_id == 2000 + phrase.part_index * 100 + phrase.phrase_index
	var all_desks = desks.size() == 4 and desks.has(0) and desks.has(3)
	runner.assert_true(passed and all_desks, "each Scoop phrase comes from the part list of a random desk")

func _test_long_list_history(runner: Node) -> void:
	var passed = true
	for list_size in [Rr3ScoopRules.HISTORY_MIN_LIST, LONG_LIST]:
		var rules = _rules(1, list_size)
		var picks: Array = []
		for ii in PICKS:
			if ii % 5 == 0:
				rules.new_round()
			var phrase = rules.next_phrase()
			passed = passed and not picks.slice(maxi(0, picks.size() - Rr3ScoopRules.HISTORY_SIZE)).has(phrase.phrase_index)
			picks.append(phrase.phrase_index)
	runner.assert_true(passed, "a long phrase list never repeats an index from the last 35 picks")

func _test_short_list_repeats(runner: Node) -> void:
	var passed = true
	for list_size in [SHORT_LIST, BOUNDARY_LIST]:
		var rules = _rules(0, list_size)
		rules.new_round()
		var repeated = false
		for ii in PICKS:
			var recent = rules.history.duplicate()
			repeated = recent.has(rules.next_phrase().phrase_index) or repeated
		passed = passed and repeated
	runner.assert_true(passed, "a list of 35 or fewer may repeat an index in the history")

func _test_history_ring(runner: Node) -> void:
	var rules = _rules(0, SHORT_LIST)
	var empty: Array = []
	empty.resize(Rr3ScoopRules.HISTORY_SIZE)
	empty.fill(-1)
	var passed = rules.history == empty
	rules.new_round()
	var picks: Array = empty.duplicate()
	for ii in Rr3ScoopRules.HISTORY_SIZE + 10:
		picks.append(rules.next_phrase().phrase_index)
		passed = passed and rules.history == picks.slice(picks.size() - Rr3ScoopRules.HISTORY_SIZE)
	rules.new_round()
	passed = passed and rules.history == picks.slice(picks.size() - Rr3ScoopRules.HISTORY_SIZE)
	runner.assert_true(passed, "every pick enters a history of the last 35 that starts empty")

func _test_right_first_try(runner: Node) -> void:
	var rules = _started()
	var outcome = rules.choose(rules.phrase.desk)
	var passed = outcome == Rr3ScoopRules.Outcome.CORRECT and rules.last_points == 2 and rules.points == 2 and rules.phrase == null
	rules.next_phrase()
	rules.choose(rules.phrase.desk)
	runner.assert_true(passed and rules.points == 4, "a right first answer scores two points and clears the phrase")

func _test_right_after_wrong(runner: Node) -> void:
	var passed = true
	for wrong_tries in [1, 2]:
		var rules = _started()
		for ii in wrong_tries:
			rules.choose(_wrong_desk(rules))
		var outcome = rules.choose(rules.phrase.desk)
		var expected = 2 if wrong_tries == 1 else 1
		passed = passed and outcome == Rr3ScoopRules.Outcome.CORRECT and rules.last_points == expected and rules.points == expected
	runner.assert_true(passed, "a right answer scores two after one miss and one after two")

func _test_first_wrong(runner: Node) -> void:
	var rules = _started(3)
	var chosen = _wrong_desk(rules)
	var phrase = rules.phrase
	var outcome = rules.choose(chosen)
	var passed = outcome == Rr3ScoopRules.Outcome.WRONG and rules.last_feedback == Rr3ScoopRules.Feedback.NOT_IN_PART
	runner.assert_true(passed and rules.feedback_part_index == rules.desk_parts[chosen] and rules.points == 0 and rules.phrase == phrase, "the first miss names the chosen desk part and keeps the phrase")

func _test_second_wrong(runner: Node) -> void:
	var rules = _started(3)
	rules.choose(_wrong_desk(rules))
	var outcome = rules.choose(_wrong_desk(rules, 2))
	var passed = outcome == Rr3ScoopRules.Outcome.WRONG and rules.last_feedback == Rr3ScoopRules.Feedback.BELONGS_TO_PART
	runner.assert_true(passed and rules.feedback_part_index == rules.phrase.part_index, "the second miss gives the target part")

func _test_third_wrong(runner: Node) -> void:
	var rules = _started(3)
	var target = rules.phrase.desk
	var part_index = rules.phrase.part_index
	rules.choose(_wrong_desk(rules))
	rules.choose(_wrong_desk(rules, 2))
	var outcome = rules.choose(_wrong_desk(rules, 3))
	var passed = outcome == Rr3ScoopRules.Outcome.REVEALED and rules.last_feedback == Rr3ScoopRules.Feedback.NAMES_PART
	passed = passed and rules.feedback_part_index == part_index and rules.selected_desk == target
	runner.assert_true(passed and rules.points == 0 and rules.last_points == 0 and rules.phrase == null, "the third miss reveals the target desk for no points")

func _test_same_wrong_desk(runner: Node) -> void:
	var rules = _started()
	var chosen = _wrong_desk(rules)
	rules.choose(chosen)
	rules.choose(chosen)
	runner.assert_true(rules.wrong_count == 2, "the same wrong desk counts two tries")

func _test_selected_desk(runner: Node) -> void:
	var rules = _started()
	var chosen = _wrong_desk(rules, 2)
	rules.choose(chosen)
	var passed = rules.selected_desk == chosen
	passed = passed and rules.choose_selected() == Rr3ScoopRules.Outcome.WRONG and rules.wrong_count == 2
	rules.move_selection(rules.phrase.desk - rules.selected_desk)
	runner.assert_true(passed and rules.choose_selected() == Rr3ScoopRules.Outcome.CORRECT, "choosing moves the highlight and the highlighted desk can answer")

func _test_ignored(runner: Node) -> void:
	var rules = _rules(0)
	rules.new_round()
	var passed = rules.choose(1) == Rr3ScoopRules.Outcome.IGNORED and rules.selected_desk == 0 and rules.wrong_count == 0
	rules.next_phrase()
	var phrase = rules.phrase
	for desk in [-1, Rr3ScoopRules.DESK_COUNT]:
		passed = passed and rules.choose(desk) == Rr3ScoopRules.Outcome.IGNORED
	runner.assert_true(passed and rules.phrase == phrase and rules.selected_desk == 0 and rules.wrong_count == 0 and rules.points == 0, "an answer with no phrase or no desk is ignored")

func _test_move_selection(runner: Node) -> void:
	var rules = _started()
	var phrase = rules.phrase
	rules.move_selection(3)
	var passed = rules.move_selection(1) == 0 and rules.move_selection(-1) == 3 and rules.selected_desk == 3
	runner.assert_true(passed and rules.points == 0 and rules.phrase == phrase, "the highlight wraps around the desks")

func _test_round_complete(runner: Node) -> void:
	var rules = _rules(0)
	var passed = true
	for case in [[9, false, 9], [10, true, 10], [11, true, 10]]:
		rules.points = case[0]
		passed = passed and rules.round_complete() == case[1] and rules.meter_count() == case[2]
	runner.assert_true(passed, "a round completes at ten points and the meter stops at ten")

func _test_feedback_clips(runner: Node) -> void:
	var rules = _rules(0)
	var clip = Rr3ScoopRules.Clip
	var passed = rules.feedback_clips(Rr3ScoopRules.Feedback.NOT_IN_PART) == [clip.OPENING_NO, clip.PHRASE, clip.PART_VOICE]
	passed = passed and rules.feedback_clips(Rr3ScoopRules.Feedback.BELONGS_TO_PART) == [clip.OPENING_SORRY, clip.PHRASE, clip.PART_VOICE]
	passed = passed and rules.feedback_clips(Rr3ScoopRules.Feedback.NAMES_PART) == [clip.OPENING_NO, clip.PHRASE, clip.PART_IS, clip.PART_VOICE, clip.PART_END]
	runner.assert_true(passed, "each feedback has its clip order")

func _test_pick_story(runner: Node) -> void:
	var passed = true
	for level in 4:
		var rules = _rules(level)
		var seen: Dictionary = {}
		for ii in ROUNDS:
			seen[rules.pick_story()] = true
		var ids = seen.keys()
		ids.sort()
		passed = passed and ids == [level * 10 + 1, level * 10 + 2, level * 10 + 3]
	runner.assert_true(passed, "stories come from the level list, all of them, with repeats")

func _test_right_voice_variant(runner: Node) -> void:
	var rules = _rules(0)
	var seen: Dictionary = {}
	for ii in ROUNDS:
		seen[rules.right_voice_variant()] = true
	var variants = seen.keys()
	variants.sort()
	runner.assert_true(variants == [0, 1, 2, 3], "right answer voices have four variants")

func _test_next_level(runner: Node) -> void:
	var levels = range(4).map(func(level): return Rr3ScoopRules.next_level(level))
	runner.assert_true(levels == [1, 2, 3, 3], "the next level stops at 3")

func _test_deadline_count(runner: Node) -> void:
	var passed = true
	for rounds in 9:
		passed = passed and Rr3ScoopRules.complete_round(rounds) == rounds + 1 and Rr3ScoopRules.deadline_due(rounds) == (rounds >= 7)
	runner.assert_true(passed, "the deadline is due from the seventh round")

func _test_intro_variant(runner: Node) -> void:
	var passed = true
	for level in 4:
		var rules = _rules(level)
		var seen: Dictionary = {}
		for ii in ROUNDS:
			seen[rules.pick_intro_variant()] = true
		passed = passed and Rr3ScoopRules.intro_variant_range(level) == Vector2i(1, level + 2)
		passed = passed and seen.size() == level + 2 and seen.has(1) and seen.has(level + 2)
	runner.assert_true(passed, "intro movie variants run from 1 to level plus 2")

func _test_deadline_variants(runner: Node) -> void:
	var passed = Rr3ScoopRules.deadline_variants(0) == [3] and Rr3ScoopRules.deadline_variants(1) == [4]
	passed = passed and Rr3ScoopRules.deadline_variants(2) == [5] and Rr3ScoopRules.deadline_variants(3) == [0, 1, 2, 3, 4, 5]
	runner.assert_true(passed, "deadline movie variants depend on the old level")

func _test_movie_sound_base(runner: Node) -> void:
	var shifted = range(6).filter(func(variant): return Rr3ScoopRules.movie_sound_base_is_shifted(variant))
	runner.assert_true(shifted == [1, 2, 4], "movie variants 1, 2, and 4 shift the sound base")

func _test_token_slide(runner: Node) -> void:
	var passed = true
	for rounds_after in range(1, 8):
		passed = passed and Rr3ScoopRules.token_slide_ticks(rounds_after) == 8 - rounds_after
	runner.assert_true(passed, "the token slide shortens with each round")

func _trace(seed_value: int) -> Array:
	var rules = _rules(3, LONG_LIST, seed_value)
	var trace: Array = []
	for ii in 10:
		trace.append(rules.new_round())
		var phrase = rules.next_phrase()
		trace.append([phrase.desk, phrase.phrase_index, rules.pick_story()])
	return trace

func _test_determinism(runner: Node) -> void:
	runner.assert_true(_trace(SEED) == _trace(SEED) and _trace(SEED) != _trace(SEED + 1), "the same seed gives the same parts, phrases, and stories")

func _test_empty_part(runner: Node) -> void:
	var rules = _rules(0, 0)
	rules.new_round()
	var passed = true
	for ii in ROUNDS:
		passed = passed and rules.next_phrase() == null and rules.phrase == null
	runner.assert_true(passed, "a part with no phrases gives no phrase")
