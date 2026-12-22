class_name RrkDinerEntranceRules
extends RefCounted

const Arrival = RrkEntranceRules.Arrival
const Exit = RrkEntranceRules.Exit

static func host_present(arrival: Arrival, first_visit: bool, carried: bool) -> bool:
	if arrival == Arrival.LEARN:
		return carried
	return arrival == Arrival.GATEWAY and not first_visit

static func mattie_click_clip(arrival: Arrival, supply_count: int) -> String:
	if arrival == Arrival.SKILL_SITE:
		return RrkAssets.P2_ENTRANCE_MAT_CLICK_SITE_SOUND
	if supply_count >= RrkProgress.SUPPLY_MAX:
		return RrkAssets.P2_ENTRANCE_MAT_CLICK_FULL_SOUND
	return RrkAssets.P2_ENTRANCE_MAT_CLICK_SOUND

static func exit_steps(arrival: Arrival, exit: Exit, host_is_present: bool) -> Array[String]:
	if arrival == Arrival.SKILL_SITE:
		if exit == Exit.CAMPSITE:
			return ["Goto2B"]
		return ["Goto2D"]
	if exit == Exit.CAMPSITE:
		if host_is_present:
			return ["Bye", "Seq2", "Seq3", "Leave"]
		return ["Leave"]
	if host_is_present:
		return ["DefSeq", "2Cto2DFrom2B"]
	return ["2Cto2DFrom2B"]

static func checks_story(arrival: Arrival, exit: Exit) -> bool:
	return arrival == Arrival.GATEWAY and exit == Exit.SKILL_SITE
