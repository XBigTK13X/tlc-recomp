extends RefCounted

const Arrival = RrkEntranceRules.Arrival
const Exit = RrkEntranceRules.Exit

func run(runner: Node) -> void:
	var restored = RrkEntranceRules.restored_arrival(Arrival.LEARN, Arrival.SKILL_SITE) == Arrival.SKILL_SITE
	restored = restored and RrkEntranceRules.restored_arrival(Arrival.GATEWAY, Arrival.SKILL_SITE) == Arrival.GATEWAY
	runner.assert_true(restored, "R1 LEARN restores the saved arrival")
	var clips = [RrkEntranceRules.mattie_click_clip(Arrival.GATEWAY, 11), RrkEntranceRules.mattie_click_clip(Arrival.GATEWAY, 12), RrkEntranceRules.mattie_click_clip(Arrival.SKILL_SITE, 12)]
	runner.assert_true(clips == [RrkAssets.P1_ENTRANCE_MAT_CLICK_SOUND, RrkAssets.P1_ENTRANCE_MAT_CLICK_FULL_SOUND, RrkAssets.P1_ENTRANCE_MAT_CLICK_SITE_SOUND], "R2 Mattie's click line follows arrival and supplies")
	var exits = [
		RrkEntranceRules.exit_sequences(Arrival.SKILL_SITE, Exit.CAMPSITE, true),
		RrkEntranceRules.exit_sequences(Arrival.GATEWAY, Exit.CAMPSITE, true),
		RrkEntranceRules.exit_sequences(Arrival.SKILL_SITE, Exit.SKILL_SITE, true),
		RrkEntranceRules.exit_sequences(Arrival.GATEWAY, Exit.SKILL_SITE, true),
		RrkEntranceRules.exit_sequences(Arrival.GATEWAY, Exit.SKILL_SITE, false),
	]
	runner.assert_true(exits == [["LeaveLong"], ["Leave"], ["GoPath1D"], ["Movie8", "Movie8B"], ["Movie8B"]], "R3 exit sequences follow the leaving table")
	var rng = RandomNumberGenerator.new()
	rng.seed = 7
	var previous = -1
	var valid = true
	for ii in 500:
		var drawn = RrkEntranceRules.draw_idle(previous, rng)
		valid = valid and drawn != previous and drawn >= 0 and drawn < 10
		previous = drawn
	runner.assert_true(valid, "R4 idle draws stay in 0..9 and never repeat")
