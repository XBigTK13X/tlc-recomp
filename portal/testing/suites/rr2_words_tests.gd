extends RefCounted

func run(runner: Node) -> void:
	var words = Rr2Words.create(JSON.parse_string(JSON.stringify(_synthetic_tables())))
	_test_word_mine(runner, words)
	_test_vowel_pond(runner, words)
	_test_match(runner, words)
	_test_dance(runner, words)
	_test_empty(runner)

func _synthetic_tables() -> Dictionary:
	return {
		"word_mine_compound_pairs": [["aa", "bb"]],
		"word_mine_blocked_words": ["cc"],
		"word_mine_family_words": {"level_1": [[{"sound_id": 1, "word": "dd"}], [{"sound_id": 2, "word": "ee"}]], "level_2": [[{"sound_id": 3, "word": "ff"}]]},
		"word_mine_family_fragments": {"level_1": [["gg"], ["hh"]], "level_2": [["ii"]]},
		"word_mine_patterns": [{"sound_id": 4, "word": "jj"}],
		"word_mine_legal_words": [["kk", "ll"]],
		"vowel_pond_word_groups": {"level_0": [[{"sound_id": 5, "word": "mm"}], [{"sound_id": 6, "word": "nn"}]]},
		"vowel_pond_demo_words": [{"sound_id": 7, "word": "oo"}],
		"match_words": ["pp", "", "qq", "rr", "ss", "tt"],
		"match_levels": [{"stride": 2, "sound_base": 100, "steps": [{"start": 1, "count": 2}, {"start": 3, "count": 1}]}],
		"dance_names": {"levels_0_1": [{"name": "Aaa", "suffix": 1}, {"name": "Bbb", "suffix": 0}], "levels_2_3": [{"name": "Ccc", "suffix": 2}]},
	}

func _test_word_mine(runner: Node, words: Rr2Words) -> void:
	runner.assert_true(words.compound_pairs() == [["aa", "bb"]] and words.blocked_words() == ["cc"], "compound pairs and blocked words are returned")
	runner.assert_true(words.family_group_count(1) == 2 and words.family_group_count(2) == 1 and words.family_group_count(3) == 0, "family groups are counted per level")
	runner.assert_true(words.family_words(1, 1) == [{"sound_id": 2, "word": "ee"}] and words.family_fragments(1, 1) == ["hh"], "family words and fragments pair by group")
	runner.assert_true(words.patterns() == [{"sound_id": 4, "word": "jj"}] and words.is_legal_word(0, "ll") and not words.is_legal_word(0, "jj") and words.legal_words(1).is_empty(), "patterns check their legal words")

func _test_vowel_pond(runner: Node, words: Rr2Words) -> void:
	runner.assert_true(words.vowel_group_count(0) == 2 and words.vowel_words(0, 1) == [{"sound_id": 6, "word": "nn"}] and words.vowel_words(0, 2).is_empty(), "vowel groups are read per level")
	runner.assert_true(words.vowel_words(0, 0)[0].sound_id is int and words.vowel_demo_words() == [{"sound_id": 7, "word": "oo"}], "sound ids are integers after JSON")

func _test_match(runner: Node, words: Rr2Words) -> void:
	runner.assert_true(words.match_stride(0) == 2 and words.match_step_count(0) == 2 and words.match_window_starts(0, 0) == [1, 3] and words.match_window_starts(0, 2).is_empty(), "match steps give window starts by stride")
	runner.assert_true(words.match_word(2) == "qq" and words.match_word(1) == "" and words.match_word(6) == "", "match words are read by index")
	runner.assert_true(words.match_sound_id(0, 3) == 102, "match sound ids count from the first step's start")

func _test_dance(runner: Node, words: Rr2Words) -> void:
	runner.assert_true(words.dance_names(0) == words.dance_names(1) and words.dance_names(1).size() == 2 and words.dance_names(2) == [{"name": "Ccc", "suffix": 2}], "dance lists split at level 2")
	runner.assert_true(words.dance_names_starting_with(0, "b") == [{"name": "Bbb", "suffix": 0}], "dance names are found by first letter")

func _test_empty(runner: Node) -> void:
	var words = Rr2Words.create({})
	runner.assert_true(words.compound_pairs().is_empty() and words.family_words(1, 0).is_empty() and words.vowel_group_count(0) == 0 and words.match_window_starts(0, 0).is_empty() and words.match_sound_id(0, 0) == 0 and words.dance_names(0).is_empty(), "missing tables answer with empty results")
