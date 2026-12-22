extends RefCounted

const Arrival = RrkEntranceRules.Arrival
const Exit = RrkEntranceRules.Exit

func run(runner: Node) -> void:
	_test_host_present(runner)
	_test_mattie_click_clip(runner)
	_test_exit_steps(runner)
	_test_checks_story(runner)

func _test_host_present(runner: Node) -> void:
	var results = [
		RrkDinerEntranceRules.host_present(Arrival.GATEWAY, true, true),
		RrkDinerEntranceRules.host_present(Arrival.GATEWAY, false, false),
		RrkDinerEntranceRules.host_present(Arrival.SKILL_SITE, false, true),
		RrkDinerEntranceRules.host_present(Arrival.LEARN, false, true),
		RrkDinerEntranceRules.host_present(Arrival.LEARN, false, false),
	]
	runner.assert_true(results == [false, true, false, true, false], "R1 Pierre is present on a later visit and carried through learn")

func _test_mattie_click_clip(runner: Node) -> void:
	var results = [
		RrkDinerEntranceRules.mattie_click_clip(Arrival.SKILL_SITE, 12),
		RrkDinerEntranceRules.mattie_click_clip(Arrival.GATEWAY, 11),
		RrkDinerEntranceRules.mattie_click_clip(Arrival.GATEWAY, 12),
	]
	var expected = [RrkAssets.P2_ENTRANCE_MAT_CLICK_SITE_SOUND, RrkAssets.P2_ENTRANCE_MAT_CLICK_SOUND, RrkAssets.P2_ENTRANCE_MAT_CLICK_FULL_SOUND]
	runner.assert_true(results == expected, "R2 Mattie's line follows the side and supply count")

func _test_exit_steps(runner: Node) -> void:
	var results: Array = []
	for exit in [Exit.CAMPSITE, Exit.SKILL_SITE]:
		for row in [[Arrival.GATEWAY, true], [Arrival.GATEWAY, false], [Arrival.SKILL_SITE, false]]:
			results.append(Array(RrkDinerEntranceRules.exit_steps(row[0], exit, row[1])))
	var expected = [["Bye", "Seq2", "Seq3", "Leave"], ["Leave"], ["Goto2B"], ["DefSeq", "2Cto2DFrom2B"], ["2Cto2DFrom2B"], ["Goto2D"]]
	runner.assert_true(results == expected, "R3 both exits follow the side and presence tables")

func _test_checks_story(runner: Node) -> void:
	var results: Array = []
	for arrival in [Arrival.GATEWAY, Arrival.SKILL_SITE]:
		for exit in [Exit.CAMPSITE, Exit.SKILL_SITE]:
			results.append(RrkDinerEntranceRules.checks_story(arrival, exit))
	runner.assert_true(results == [false, true, false, false], "R4 only the gateway side tells a story on the way to the site")
