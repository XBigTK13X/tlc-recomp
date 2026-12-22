extends RefCounted

const Rules = preload("res://game/rrk/action_reaction/rrk_action_reaction_rules.gd")
const After = RrkActionReactionRules.After
const Story = RrkActionReactionRules.Story

func run(runner: Node) -> void:
	_test_start(runner)
	_test_turn_page(runner)
	_test_endings(runner)
	_test_replay(runner)
	_test_other_story(runner)

func _stories() -> Array:
	var stories: Array = []
	for label in ["first", "second"]:
		var chains: Array = [[[0, label + "_tell", After.CLICK], [-1, label + "_ask", After.AUTO], [1, label + "_choose", After.ENDINGS]]]
		for ending in 3:
			chains.append([[2 + ending, label + "_ending" + str(ending), After.CLICK], [8, label + "_next", After.NEXT]])
		stories.append(chains)
	return stories

func _at_endings() -> Rules:
	var rules = Rules.create(_stories())
	rules.turn_page()
	rules.turn_page()
	return rules

func _at_next() -> Rules:
	var rules = _at_endings()
	rules.choose_ending(0)
	rules.turn_page()
	return rules

func _test_start(runner: Node) -> void:
	var rules = Rules.create(_stories())
	var ok = rules.story() == Story.PIE and rules.cel() == 0 and rules.sound() == "first_tell" and rules.after() == After.CLICK
	runner.assert_true(ok, "R1 a new object is pie, chain 0, record 0")

func _test_turn_page(runner: Node) -> void:
	var rules = Rules.create(_stories())
	var ok = rules.turn_page() and rules.sound() == "first_ask" and rules.cel() == -1
	ok = ok and rules.turn_page() and rules.sound() == "first_choose"
	ok = ok and not rules.turn_page() and rules.sound() == "first_choose"
	var next = _at_next()
	ok = ok and not next.turn_page() and next.sound() == "first_next"
	runner.assert_true(ok, "R2 pages turn only after CLICK or AUTO")

func _test_endings(runner: Node) -> void:
	var ok = not Rules.create(_stories()).choose_ending(0)
	for ending in 3:
		var rules = _at_endings()
		ok = ok and not rules.choose_ending(3) and not rules.choose_ending(-1)
		ok = ok and rules.choose_ending(ending) and rules.sound() == "first_ending" + str(ending)
	runner.assert_true(ok, "R3 an ending choice goes to its chain only at ENDINGS")

func _test_replay(runner: Node) -> void:
	var ok = not _at_endings().replay_story()
	var rules = _at_next()
	ok = ok and rules.replay_story() and rules.story() == Story.PIE and rules.cel() == -1 and rules.sound() == "first_ask"
	runner.assert_true(ok, "R4 replaying goes to the blank record of the same story")

func _test_other_story(runner: Node) -> void:
	var ok = not _at_endings().other_story()
	var rules = _at_next()
	ok = ok and rules.other_story() and rules.story() == Story.BUBBLES and rules.sound() == "second_tell"
	rules.turn_page()
	rules.turn_page()
	rules.choose_ending(1)
	rules.turn_page()
	ok = ok and rules.other_story() and rules.story() == Story.PIE and rules.sound() == "first_tell"
	runner.assert_true(ok, "R5 the other story starts at its first record, both ways")
