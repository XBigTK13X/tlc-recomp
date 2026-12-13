extends RefCounted

func run(runner: Node) -> void:
	var words = Rr3Words.create(_tables())
	_test_strings(runner, words)
	_test_scoop(runner, words)
	_test_missing(runner, Rr3Words.create({}))

func _tables() -> Dictionary:
	return {
		"ui_strings": {"sentence_part_where": "Spot", "greeting": "Hello"},
		"scoop_levels": [{"sound_container": "LEVEL1", "parts": [
			{"part": "who_what", "phrases": [{"text": "a cat", "sound_id": 7.0}]},
			{"part": "where", "phrases": [{"text": "here", "sound_id": 8.0}, {"text": "there", "sound_id": 9.0}]},
		]}],
		"scoop_stories": [[{"text_id": 40.0, "text": "A tale."}]],
		"scoop_feedback_voices": {"names_part": [21.0, 22.0]},
	}

func _test_strings(runner: Node, words: Rr3Words) -> void:
	runner.assert_true(words.ui_string("greeting") == "Hello" and words.sentence_part_label("where") == "Spot", "RR3 words read UI strings and sentence part labels")

func _test_scoop(runner: Node, words: Rr3Words) -> void:
	runner.assert_true(words.scoop_parts(0) == ["who_what", "where"], "RR3 words list the sentence parts of a level in order")
	runner.assert_true(words.scoop_phrases(0, 1) == [{"text": "here", "sound_id": 8}, {"text": "there", "sound_id": 9}], "RR3 words give phrases with whole sound ids")
	runner.assert_true(words.scoop_sound_container(0) == "LEVEL1", "RR3 words give the level sound container")
	runner.assert_true(words.scoop_stories(0) == [{"text_id": 40, "text": "A tale."}], "RR3 words give the stories of a level")
	runner.assert_true(words.scoop_feedback_sound_id("names_part", 1) == 22, "RR3 words give the feedback voice of a part")

func _test_missing(runner: Node, words: Rr3Words) -> void:
	var empty = words.ui_string("greeting") == "" and words.scoop_parts(0).is_empty() and words.scoop_phrases(0, 0).is_empty()
	empty = empty and words.scoop_stories(-1).is_empty() and words.scoop_sound_container(3) == "" and words.scoop_feedback_sound_id("names_part", 0) == 0
	runner.assert_true(empty, "RR3 words answer empty for missing tables")
