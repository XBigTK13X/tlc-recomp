extends RefCounted

const Rules = preload("res://game/rrk/closing/rrk_closing_rules.gd")

func run(runner: Node) -> void:
	_test_opening(runner)
	_test_story_numbers(runner)
	_test_toggles(runner)
	_test_story_end(runner)
	_test_kid_reply(runner)
	_test_credits(runner)
	_test_stop(runner)

func _free_rules() -> Rules:
	var rules = Rules.new()
	rules.phase = Rules.Phase.FREE
	return rules

func _test_opening(runner: Node) -> void:
	runner.assert_true(Rules.opening_clip(0) == 0 and Rules.opening_clip(2) == 0, "an even story version opens with the first clip")
	runner.assert_true(Rules.opening_clip(1) == 1 and Rules.opening_clip(3) == 1, "an odd story version opens with the second clip")

func _test_story_numbers(runner: Node) -> void:
	var first = [Rules.story_for("babs", false), Rules.story_for("reader", false), Rules.story_for("pierre", false), Rules.story_for("baby_bear", false)]
	var second = [Rules.story_for("babs", true), Rules.story_for("reader", true), Rules.story_for("pierre", true), Rules.story_for("baby_bear", true)]
	runner.assert_true(first == [1, 2, 3, 4] and second == [5, 6, 7, 8], "story numbers follow the character table " + str(first) + str(second))
	runner.assert_true(Rules.story_for("mattie", false) == 9 and Rules.story_for("mattie", true) == 9, "Mattie has one song")

func _test_toggles(runner: Node) -> void:
	var rules = _free_rules()
	var sequence: Array = []
	for character in ["babs", "babs", "reader", "mattie", "babs", "pierre", "baby_bear", "pierre"]:
		sequence.append(rules.character_clicked(character))
		rules.story_ended()
	runner.assert_true(sequence == [1, 5, 2, 9, 1, 3, 4, 7], "each character alternates on its own and Mattie never changes a toggle " + str(sequence))
	var busy = Rules.new()
	runner.assert_true(busy.character_clicked("babs") == 0, "no story starts before free play")

func _test_story_end(runner: Node) -> void:
	var rules = _free_rules()
	rules.character_clicked("reader")
	runner.assert_true(rules.phase == Rules.Phase.STORY and rules.story == 2, "a click starts the story")
	rules.story_ended()
	runner.assert_true(rules.phase == Rules.Phase.FREE and rules.story == 0, "the end of a story returns to free play")
	rules.story_ended()
	runner.assert_true(rules.phase == Rules.Phase.FREE, "ending nothing changes nothing")
	runner.assert_true(rules.character_clicked("reader") == 6, "the toggle survives the end of the story")

func _test_kid_reply(runner: Node) -> void:
	var rules = Rules.new()
	var replies: Array = []
	for roll in 4:
		replies.append(rules.kid_reply(roll))
	runner.assert_true(replies == RrkAssets.CLOSING_KID_REPLY_INDEXES, "a roll of zero to three picks one of the four replies")

func _test_credits(runner: Node) -> void:
	var rules = Rules.new()
	rules.begin_credits()
	var results: Array = []
	var pages: Array = [rules.credit_page()]
	for ii in Rules.CREDIT_PAGES:
		results.append(rules.advance_credits())
		pages.append(rules.credit_page())
	runner.assert_true(results.slice(0, 11) == [true, true, true, true, true, true, true, true, true, true, true] and results[11] == false, "credits advance eleven times and end on the twelfth call")
	runner.assert_true(pages[0] == 0 and pages[11] == 11 and pages[12] == 11, "credit pages run from zero to eleven")
	runner.assert_true(rules.phase == Rules.Phase.DONE, "the credits end in the done phase")

func _test_stop(runner: Node) -> void:
	var rules = _free_rules()
	runner.assert_true(rules.stop_pressed() and rules.phase == Rules.Phase.SPIKE, "stop in free play starts Spike")
	runner.assert_true(not rules.stop_pressed(), "stop is ignored outside free play")
	var intro = Rules.new()
	intro.phase = Rules.Phase.CAMPFIRE_INTRO
	runner.assert_true(not intro.stop_pressed() and intro.phase == Rules.Phase.CAMPFIRE_INTRO, "stop is ignored during the intro")
