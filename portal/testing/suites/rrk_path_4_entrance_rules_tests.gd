extends RefCounted

const Arrival = RrkEntranceRules.Arrival
const Exit = RrkEntranceRules.Exit

func run(runner: Node) -> void:
	_test_host_present(runner)
	_test_mattie_clip(runner)
	_test_baby_clip(runner)
	_test_exit_steps(runner)
	_test_checks_story(runner)
	_test_idle_action(runner)

func _test_host_present(runner: Node) -> void:
	var ok = not RrkPaintEntranceRules.host_present(Arrival.GATEWAY, true, true) and RrkPaintEntranceRules.host_present(Arrival.GATEWAY, false, false)
	ok = ok and not RrkPaintEntranceRules.host_present(Arrival.SKILL_SITE, false, true)
	ok = ok and RrkPaintEntranceRules.host_present(Arrival.LEARN, false, true) and not RrkPaintEntranceRules.host_present(Arrival.LEARN, false, false)
	runner.assert_true(ok, "R1 host presence by arrival and visit")

func _test_mattie_clip(runner: Node) -> void:
	var ok = RrkPaintEntranceRules.mattie_click_clip(Arrival.SKILL_SITE, false, 12) == RrkAssets.P4_ENTRANCE_MAT_CLICK_SITE_SOUND
	ok = ok and RrkPaintEntranceRules.mattie_click_clip(Arrival.GATEWAY, true, 12) == RrkAssets.P4_ENTRANCE_MAT_CLICK_SOUND
	ok = ok and RrkPaintEntranceRules.mattie_click_clip(Arrival.GATEWAY, false, 11) == RrkAssets.P4_ENTRANCE_MAT_CLICK_SOUND
	ok = ok and RrkPaintEntranceRules.mattie_click_clip(Arrival.GATEWAY, false, 12) == RrkAssets.P4_ENTRANCE_MAT_CLICK_FULL_SOUND
	runner.assert_true(ok, "R2 the Mattie click clip")

func _test_baby_clip(runner: Node) -> void:
	var ok = RrkPaintEntranceRules.baby_click_clip(11) == RrkAssets.P4_ENTRANCE_BABY_CLICK_SOUND
	ok = ok and RrkPaintEntranceRules.baby_click_clip(12) == RrkAssets.P4_ENTRANCE_BABY_CLICK_FULL_SOUND
	runner.assert_true(ok, "R3 the Baby Bear click clip")

func _test_exit_steps(runner: Node) -> void:
	var ok = RrkPaintEntranceRules.exit_steps(Arrival.GATEWAY, Exit.CAMPSITE, true, false).is_empty()
	ok = ok and RrkPaintEntranceRules.exit_steps(Arrival.SKILL_SITE, Exit.CAMPSITE, false, false) == ["Goto4B"]
	ok = ok and RrkPaintEntranceRules.exit_steps(Arrival.GATEWAY, Exit.SKILL_SITE, false, true) == ["FastTo4D"]
	ok = ok and RrkPaintEntranceRules.exit_steps(Arrival.GATEWAY, Exit.SKILL_SITE, true, false) == ["Goto4D", "Goto4D"]
	ok = ok and RrkPaintEntranceRules.exit_steps(Arrival.GATEWAY, Exit.SKILL_SITE, false, false) == ["FastTo4D"]
	ok = ok and RrkPaintEntranceRules.exit_steps(Arrival.SKILL_SITE, Exit.SKILL_SITE, false, false) == ["BackTo4D"]
	runner.assert_true(ok, "R4 the exit steps")

func _test_checks_story(runner: Node) -> void:
	var ok = RrkPaintEntranceRules.checks_story(Arrival.GATEWAY, Exit.SKILL_SITE) and not RrkPaintEntranceRules.checks_story(Arrival.GATEWAY, Exit.CAMPSITE)
	ok = ok and not RrkPaintEntranceRules.checks_story(Arrival.SKILL_SITE, Exit.SKILL_SITE) and not RrkPaintEntranceRules.checks_story(Arrival.SKILL_SITE, Exit.CAMPSITE)
	runner.assert_true(ok, "R5 the story check on leaving")

func _test_idle_action(runner: Node) -> void:
	var actions: Array = []
	for draw in RrkPaintEntranceRules.IDLE_DRAWS:
		actions.append(RrkPaintEntranceRules.idle_action(draw, Arrival.GATEWAY, false, true))
	var ok = actions == ["flowers", "bee", "mailbox", "easel", "mattie", "baby"]
	ok = ok and RrkPaintEntranceRules.idle_action(5, Arrival.GATEWAY, true, false) == "mattie"
	ok = ok and RrkPaintEntranceRules.idle_action(5, Arrival.SKILL_SITE, false, false) == "mattie"
	ok = ok and RrkPaintEntranceRules.idle_action(5, Arrival.GATEWAY, false, false) == ""
	runner.assert_true(ok, "R6 the idle actions")
