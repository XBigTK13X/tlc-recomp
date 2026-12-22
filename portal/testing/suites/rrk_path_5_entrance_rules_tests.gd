extends RefCounted

const Arrival = RrkEntranceRules.Arrival
const Exit = RrkEntranceRules.Exit

func run(runner: Node) -> void:
	_test_host_present(runner)
	_test_mattie_far(runner)
	_test_mattie_clip(runner)
	_test_exit_steps(runner)
	_test_learn_steps(runner)
	_test_checks_story(runner)
	_test_idle_action(runner)

func _test_host_present(runner: Node) -> void:
	var ok = not RrkLakeEntranceRules.host_present(Arrival.GATEWAY, true, true) and RrkLakeEntranceRules.host_present(Arrival.GATEWAY, false, false)
	ok = ok and not RrkLakeEntranceRules.host_present(Arrival.SKILL_SITE, false, true)
	ok = ok and RrkLakeEntranceRules.host_present(Arrival.LEARN, false, true) and not RrkLakeEntranceRules.host_present(Arrival.LEARN, false, false)
	runner.assert_true(ok, "R1 host presence by arrival and visit")

func _test_mattie_far(runner: Node) -> void:
	var ok = RrkLakeEntranceRules.mattie_far(Arrival.SKILL_SITE) and not RrkLakeEntranceRules.mattie_far(Arrival.GATEWAY)
	runner.assert_true(ok and not RrkLakeEntranceRules.mattie_far(Arrival.LEARN), "R2 Mattie is far only after the skill site")

func _test_mattie_clip(runner: Node) -> void:
	var ok = RrkLakeEntranceRules.mattie_click_clip(true, true) == RrkAssets.P5_ENTRANCE_MAT_CLICK_FAR_SOUND
	ok = ok and RrkLakeEntranceRules.mattie_click_clip(false, true) == RrkAssets.P5_ENTRANCE_MAT_CLICK_FIRST_SOUND
	ok = ok and RrkLakeEntranceRules.mattie_click_clip(false, false) == RrkAssets.P5_ENTRANCE_MAT_CLICK_SOUND
	runner.assert_true(ok, "R3 the Mattie click clip")

func _test_exit_steps(runner: Node) -> void:
	var ok = RrkLakeEntranceRules.exit_steps(false, Exit.CAMPSITE, true) == ["SayBye", "ReaderWaves", "ExitToLeft"]
	ok = ok and RrkLakeEntranceRules.exit_steps(false, Exit.CAMPSITE, false) == ["ExitToLeft"]
	ok = ok and RrkLakeEntranceRules.exit_steps(true, Exit.CAMPSITE, false) == ["ExitToLeftPos2"]
	ok = ok and RrkLakeEntranceRules.exit_steps(false, Exit.SKILL_SITE, true) == ["ReaderLine", "ReaderPaddles", "ExitToRight"]
	ok = ok and RrkLakeEntranceRules.exit_steps(false, Exit.SKILL_SITE, false) == ["ExitToRight"]
	ok = ok and RrkLakeEntranceRules.exit_steps(true, Exit.SKILL_SITE, false) == ["ExitToRightPos2"]
	runner.assert_true(ok, "R4 the west and southeast exit steps")

func _test_learn_steps(runner: Node) -> void:
	var ok = RrkLakeEntranceRules.learn_steps(false, true) == ["MattieLine", "GotoLibrary"]
	ok = ok and RrkLakeEntranceRules.learn_steps(false, false) == ["GotoLibrary"]
	runner.assert_true(ok and RrkLakeEntranceRules.learn_steps(true, false) == ["GotoLibraryPos2"], "R5 the library exit steps")

func _test_checks_story(runner: Node) -> void:
	var ok = RrkLakeEntranceRules.checks_story(false, Exit.SKILL_SITE) and not RrkLakeEntranceRules.checks_story(false, Exit.CAMPSITE)
	ok = ok and not RrkLakeEntranceRules.checks_story(true, Exit.SKILL_SITE) and not RrkLakeEntranceRules.checks_story(true, Exit.CAMPSITE)
	runner.assert_true(ok, "R6 the story check on leaving")

func _test_idle_action(runner: Node) -> void:
	var actions: Array = []
	for draw in RrkLakeEntranceRules.IDLE_DRAWS:
		actions.append(RrkLakeEntranceRules.idle_action(draw, true, true))
	var ok = actions == ["mattie", "squirrel", "reader", "sneeze", "yawn", "tail", "barrel", "plant"]
	ok = ok and RrkLakeEntranceRules.idle_action(2, false, false) == "" and RrkLakeEntranceRules.idle_action(5, false, true) == ""
	runner.assert_true(ok, "R7 the idle actions")
