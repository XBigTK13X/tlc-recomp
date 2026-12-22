extends RefCounted

const Arrival = RrkEntranceRules.Arrival
const Exit = RrkEntranceRules.Exit

func run(runner: Node) -> void:
	_test_host_present(runner)
	_test_greeting_steps(runner)
	_test_mattie_click_clip(runner)
	_test_exit_steps(runner)
	_test_checks_story(runner)

func _test_host_present(runner: Node) -> void:
	var results = [
		RrkLumberEntranceRules.host_present(Arrival.GATEWAY, true, true),
		RrkLumberEntranceRules.host_present(Arrival.GATEWAY, false, false),
		RrkLumberEntranceRules.host_present(Arrival.SKILL_SITE, false, true),
		RrkLumberEntranceRules.host_present(Arrival.LEARN, false, true),
		RrkLumberEntranceRules.host_present(Arrival.LEARN, false, false),
	]
	runner.assert_true(results == [false, true, false, true, false], "R1 Babs is present on a later visit and carried through learn")

func _test_greeting_steps(runner: Node) -> void:
	var early = [RrkLumberEntranceRules.STEP_BABS_WELCOME, RrkLumberEntranceRules.STEP_MATTIE_YUP]
	var late = [RrkLumberEntranceRules.STEP_BABS_LATE]
	var ok = RrkLumberEntranceRules.greeting_steps(11) == early and RrkLumberEntranceRules.greeting_steps(12) == late
	runner.assert_true(ok, "R2 the later greeting changes at 12 supplies")

func _test_mattie_click_clip(runner: Node) -> void:
	var results = [
		RrkLumberEntranceRules.mattie_click_clip(Arrival.SKILL_SITE, 12),
		RrkLumberEntranceRules.mattie_click_clip(Arrival.GATEWAY, 11),
		RrkLumberEntranceRules.mattie_click_clip(Arrival.GATEWAY, 12),
	]
	var expected = [RrkAssets.P3_ENTRANCE_MAT_CLICK_SITE_SOUND, RrkAssets.P3_ENTRANCE_MAT_CLICK_SOUND, RrkAssets.P3_ENTRANCE_MAT_CLICK_FULL_SOUND]
	runner.assert_true(results == expected, "R3 Mattie's line follows the side and supply count")

func _test_exit_steps(runner: Node) -> void:
	var results = [
		RrkLumberEntranceRules.exit_steps(Arrival.GATEWAY, Exit.CAMPSITE, true, false),
		RrkLumberEntranceRules.exit_steps(Arrival.SKILL_SITE, Exit.CAMPSITE, false, false),
		RrkLumberEntranceRules.exit_steps(Arrival.GATEWAY, Exit.SKILL_SITE, true, false),
		RrkLumberEntranceRules.exit_steps(Arrival.GATEWAY, Exit.SKILL_SITE, false, false),
		RrkLumberEntranceRules.exit_steps(Arrival.GATEWAY, Exit.SKILL_SITE, false, true),
		RrkLumberEntranceRules.exit_steps(Arrival.SKILL_SITE, Exit.SKILL_SITE, false, false),
	]
	var expected = [[], ["Goto3B"], ["Pause", "Goto3D", "Animate"], ["Goto3D"], ["Goto3D"], ["BackTo3D"]]
	runner.assert_true(results == expected, "R4 the exit walks match both tables")

func _test_checks_story(runner: Node) -> void:
	var results = [
		RrkLumberEntranceRules.checks_story(Arrival.GATEWAY, Exit.SKILL_SITE),
		RrkLumberEntranceRules.checks_story(Arrival.SKILL_SITE, Exit.SKILL_SITE),
		RrkLumberEntranceRules.checks_story(Arrival.GATEWAY, Exit.CAMPSITE),
		RrkLumberEntranceRules.checks_story(Arrival.SKILL_SITE, Exit.CAMPSITE),
	]
	runner.assert_true(results == [true, false, false, false], "R5 only the gateway side tells a story on the way east")
