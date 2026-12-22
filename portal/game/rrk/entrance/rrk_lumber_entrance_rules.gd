class_name RrkLumberEntranceRules
extends RefCounted

const Arrival = RrkEntranceRules.Arrival
const Exit = RrkEntranceRules.Exit

const LATE_SUPPLIES = 12
const IDLE_DRAWS = 7
const STEP_BABS_WELCOME = "babs_welcome"
const STEP_MATTIE_YUP = "mattie_yup"
const STEP_BABS_LATE = "babs_late"

static func host_present(arrival: Arrival, first_visit: bool, carried: bool) -> bool:
	match arrival:
		Arrival.GATEWAY:
			return not first_visit
		Arrival.SKILL_SITE:
			return false
		_:
			return carried

static func greeting_steps(supply_count: int) -> Array[String]:
	if supply_count >= LATE_SUPPLIES:
		return [STEP_BABS_LATE]
	return [STEP_BABS_WELCOME, STEP_MATTIE_YUP]

static func mattie_click_clip(arrival: Arrival, supply_count: int) -> String:
	if arrival == Arrival.SKILL_SITE:
		return RrkAssets.P3_ENTRANCE_MAT_CLICK_SITE_SOUND
	if supply_count >= LATE_SUPPLIES:
		return RrkAssets.P3_ENTRANCE_MAT_CLICK_FULL_SOUND
	return RrkAssets.P3_ENTRANCE_MAT_CLICK_SOUND

static func exit_steps(arrival: Arrival, exit: Exit, host_is_present: bool, first_visit: bool) -> Array[String]:
	if exit == Exit.CAMPSITE:
		if arrival == Arrival.SKILL_SITE:
			return ["Goto3B"]
		return []
	if arrival == Arrival.SKILL_SITE:
		return ["BackTo3D"]
	if host_is_present and not first_visit:
		return ["Pause", "Goto3D", "Animate"]
	return ["Goto3D"]

static func checks_story(arrival: Arrival, exit: Exit) -> bool:
	return arrival == Arrival.GATEWAY and exit == Exit.SKILL_SITE
