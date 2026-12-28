extends RefCounted

const Rules = preload("res://game/rrk/camp_library/rrk_camp_library_rules.gd")

func run(runner: Node) -> void:
	_test_clips(runner)

static func synthetic_table() -> Dictionary:
	var characters: Array = []
	for ii in 4:
		characters.append({"token": "TOKEN%d" % ii, "pronoun": "HE" if ii < 2 else "SHE", "name_clip": "name%d" % ii, "place_question": "placeq%d" % ii, "action_question": "actionq%d" % ii})
	var places: Array = []
	for ii in 4:
		places.append({"name": "Place%d" % ii, "name_clip": "placename%d" % ii})
	var animal_names: Array = []
	var action_names: Array = []
	for row in 4:
		animal_names.append(["animal%d_%d" % [row, 0], "animal%d_%d" % [row, 1], "animal%d_%d" % [row, 2]])
		action_names.append(["action%d_%d" % [row, 0], "action%d_%d" % [row, 1], "action%d_%d" % [row, 2]])
	return {
		"characters": characters,
		"places": places,
		"weather_names": ["weather0", "weather1", "weather2"],
		"animal_names": animal_names,
		"action_names": action_names,
		"place_clips": _keys("placeclip", 16),
		"weather_questions": ["weatherq0", "weatherq1"],
		"weather_clips": _keys("weatherclip", 6),
		"animal_questions": _keys("animalq", 16),
		"animal_clips": _keys("animalclip", 48),
		"action_clips": _keys("actionclip", 48),
		"saved_lines": ["saved", "savedfull"],
		"cues": {
			"place_question": _cues(4, 10),
			"weather_question": _cues(4, 20),
			"animal_question": _cues(16, 30),
			"action_question": _cues(4, 40),
			"place": _cues(16, 50),
			"weather": _cues(12, 60),
			"animal": _cues(48, 70),
			"action": _cues(48, 80),
		},
		"pages": [
			{"question": _keys("t0q", 4), "completed": _keys("t0c", 16)},
			{"question": _keys("t1q", 2), "completed": _keys("t1c", 6)},
			{"question": _keys("t2q", 16), "completed": _keys("t2c", 48)},
			{"question": _keys("t3q", 16), "completed": _keys("t3c", 48)},
		],
	}

static func _keys(prefix: String, count: int) -> Array:
	var keys: Array = []
	for ii in count:
		keys.append("%s%d" % [prefix, ii])
	return keys

static func _cues(count: int, base: int) -> Array:
	var rows: Array = []
	for ii in count:
		rows.append([base, ii])
	return rows

static func empty_books() -> Array:
	var books: Array = []
	for ii in 16:
		books.append([-1, -1, -1, -1, -1])
	return books

func _test_clips(runner: Node) -> void:
	var rules = Rules.create(synthetic_table(), empty_books())
	rules.begin_story(2)
	runner.assert_true(rules.text_key(0) == "t0q2" and rules.clip(0).sound == "placeq2" and rules.clip(0).cues == [10, 2], "R6 page 1 asks with the character rows")
	rules.choose(3)
	runner.assert_true(rules.text_key(0) == "t0c11" and rules.clip(0).sound == "placeclip11" and rules.clip(0).cues == [50, 11], "R6 page 1 completed uses character times four plus place")
	rules.page = 1
	runner.assert_true(rules.text_key(1) == "t1q1" and rules.clip(1).sound == "weatherq1" and rules.clip(1).cues == [20, 2], "R6 page 2 asks by pronoun, cues by character")
	rules.choose(2)
	runner.assert_true(rules.text_key(1) == "t1c5" and rules.clip(1).sound == "weatherclip5" and rules.clip(1).cues == [60, 8], "R6 page 2 completed uses pronoun times three plus choice, cues character times three plus choice")
	rules.page = 2
	runner.assert_true(rules.text_key(2) == "t2q11" and rules.clip(2).sound == "animalq11" and rules.clip(2).cues == [30, 11], "R6 page 3 asks by character and place")
	rules.choose(1)
	runner.assert_true(rules.text_key(2) == "t2c34" and rules.clip(2).sound == "animalclip34" and rules.clip(2).cues == [70, 34], "R6 page 3 completed uses the pair times three plus choice")
	rules.page = 3
	runner.assert_true(rules.text_key(3) == "t3q11" and rules.clip(3).sound == "actionq2" and rules.clip(3).cues == [40, 2], "R6 page 4 asks by pair text, character clip")
	rules.choose(2)
	runner.assert_true(rules.text_key(3) == "t3c35" and rules.clip(3).sound == "actionclip35" and rules.clip(3).cues == [80, 35], "R6 page 4 completed uses the pair times three plus choice")
	var other = Rules.create(synthetic_table(), empty_books())
	other.begin_story(1)
	other.page = 1
	var shared = other.text_key(1)
	other.begin_story(0)
	other.page = 1
	var same_pronoun = shared == other.text_key(1)
	other.begin_story(3)
	other.page = 1
	runner.assert_true(same_pronoun and other.text_key(1) == "t1q1" and shared == "t1q0", "R7 characters 0 and 1 share a pronoun row, 2 and 3 the other")
	other.choose(0)
	runner.assert_true(other.text_key(1) == "t1c3" and other.clip(1).sound == "weatherclip3", "R7 the pronoun index offsets the completed rows")
	rules.place = 2
	runner.assert_true(rules.option_clip(0, 3) == "placename3" and rules.option_clip(1, 1) == "weather1" and rules.option_clip(2, 2) == "animal2_2" and rules.option_clip(3, 0) == "action2_0", "R8 option clips follow the stored name rows")
