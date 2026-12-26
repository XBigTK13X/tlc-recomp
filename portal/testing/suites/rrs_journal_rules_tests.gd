extends RefCounted

const PHRASE = "Long ago"
const ENTRIES = ["\"Long ago\"", "\"One fine day,\"", "ant", "bee", "cat", "don't", "elk", "zebra", "fox", "gnu", "hen", "*", "yak"]

func run(runner: Node) -> void:
	_test_level(runner)
	_test_word_points(runner)
	_test_signs(runner)
	_test_phrases(runner)
	_test_after_phrase(runner)
	_test_forms(runner)
	_test_list_order(runner)
	_test_lengths(runner)
	_test_limit(runner)
	_test_finished(runner)
	_test_turns_and_gate(runner)

func _score(text: String) -> int:
	return RrsJournalRules.score(text, ENTRIES)

func _words(text: String) -> Array:
	return Array(RrsJournalRules.words_of(text, [PHRASE]))

func _test_level(runner: Node) -> void:
	var levels = [1, 5, 9].map(func(activity): return RrsJournalRules.level_for(activity))
	runner.assert_eq(levels, [0, 1, 2], "journal activities 1, 5, 9 are levels 0, 1, 2")
	runner.assert_eq([RrsJournalRules.level_for(-8), RrsJournalRules.level_for(40)], [0, 2], "the journal level is held in range")

func _test_word_points(runner: Node) -> void:
	runner.assert_eq(_score("cat"), 50, "a listed word earns 50")
	runner.assert_eq(_score("dog"), 40, "another word earns 40")
	runner.assert_eq(_score("cat cat\ndog dog"), 180, "repeated words count every time")

func _test_signs(runner: Node) -> void:
	runner.assert_eq([_score(""), _score("  \n "), _score(". , ! ? - “ ” ‘ ’ [ ] …")], [0, 0, 0], "no text, spaces, and signs earn nothing")
	runner.assert_eq(_words("...cat (bee"), ["cat", "bee"], "leading signs are passed over")
	runner.assert_eq(_words("one,two one-two"), ["one,two", "one-two"], "only a space or a line break ends a word")
	runner.assert_eq(_words("ant\nbee\r\ncat"), ["ant", "bee", "cat"], "line breaks end words")

func _test_phrases(runner: Node) -> void:
	runner.assert_eq(_score("Long ago "), 0, "a given beginning earns nothing")
	runner.assert_eq(_words("Long ago cat bee"), ["cat", "bee"], "words after a beginning count")
	runner.assert_eq(_words("(Long ago cat"), ["cat"], "a beginning is found behind leading signs")
	runner.assert_eq(_words("long ago cat"), ["long", "ago", "cat"], "a beginning with another capital is words")
	runner.assert_eq(_words("cat Long ago bee"), ["cat", "bee"], "a beginning is passed over at any word start")
	runner.assert_eq(_score("One fine day, cat"), 50, "the second beginning of the list earns nothing")

func _test_after_phrase(runner: Node) -> void:
	runner.assert_eq(_words("Long agoxcat"), ["cat"], "the character after a beginning is passed over")
	runner.assert_eq(_score("Long ago"), 0, "a text ending with a beginning earns nothing")
	runner.assert_eq(_words("Long ag"), ["Long", "ag"], "a cut beginning is words")

func _test_forms(runner: Node) -> void:
	runner.assert_eq(_score("CaT cat... ELK!\""), 150, "capitals and trailing signs do not hinder a find")
	runner.assert_eq(_score("don‘t"), 50, "the editor apostrophe finds a straight one")
	runner.assert_eq(_words("“cat‘"), ["cat'"], "editor quotes read as straight quotes")
	runner.assert_eq([RrsJournalRules.normalized("Ab3{'."), RrsJournalRules.normalized("...")], ["ab3{", ""], "trailing signs below the braces are dropped")

func _test_list_order(runner: Node) -> void:
	runner.assert_eq(RrsJournalRules.find_entry("Cat", ENTRIES), 4, "a find gives the place in the list")
	runner.assert_eq([RrsJournalRules.find_entry("zebra", ENTRIES), _score("zebra")], [-1, 40], "an entry out of order is missed")
	runner.assert_eq([RrsJournalRules.find_entry("yak", ENTRIES), _score("yak")], [-1, 40], "entries after the end mark are never found")

func _test_lengths(runner: Node) -> void:
	var long_entry = "a".repeat(49)
	runner.assert_eq(RrsJournalRules.find_entry(long_entry + "bcd", [long_entry]), 0, "only 49 characters are compared")
	runner.assert_eq(RrsJournalRules.find_entry("a".repeat(48) + "b", [long_entry]), -1, "the 49th character is compared")
	runner.assert_eq([_words("a".repeat(127)).size(), _words("a".repeat(128)).size(), _words("a".repeat(255)).size()], [1, 2, 3], "a long run counts again for each further 127")
	runner.assert_eq([RrsJournalRules.normalized("catébee"), _score("catébee")], ["cat", 50], "a high code cuts the word")
	runner.assert_eq(_score("écat"), 40, "a word starting with a high code is still a word")

func _test_limit(runner: Node) -> void:
	runner.assert_eq([_score("cat ".repeat(39)), _score("cat ".repeat(40)), _score("cat ".repeat(60))], [1950, 2000, 2000], "the journal score stops at 2000")

func _test_finished(runner: Node) -> void:
	runner.assert_eq([RrsJournalRules.is_finished(299), RrsJournalRules.bonus(299)], [false, 0], "299 points are not finished")
	runner.assert_eq([RrsJournalRules.is_finished(300), RrsJournalRules.bonus(300)], [true, 200], "300 points are finished with the bonus")

func _test_turns_and_gate(runner: Node) -> void:
	var turns = range(4).map(func(turn): return RrsJournalRules.reminder_turn(turn))
	runner.assert_eq(turns, [0, 1, 2, 0], "journal reminders take turns")
	runner.assert_eq([RrsJournalRules.region_ready(1999, 1000), RrsJournalRules.region_ready(2000, 1000)], [false, true], "a region waits 1000 ms after the last start")
	runner.assert_eq([RrsJournalRules.region_ready(1124, 125), RrsJournalRules.region_ready(1125, 125)], [false, true], "the regions open 1125 ms after entry")
