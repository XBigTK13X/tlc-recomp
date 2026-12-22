class_name RrkPaintEntranceRules
extends RefCounted

const Arrival = RrkEntranceRules.Arrival
const Exit = RrkEntranceRules.Exit

const LATE_SUPPLIES = 12
const IDLE_DRAWS = 6
const IDLE_FLOWERS = "flowers"
const IDLE_BEE = "bee"
const IDLE_MAILBOX = "mailbox"
const IDLE_EASEL = "easel"
const IDLE_MATTIE = "mattie"
const IDLE_BABY = "baby"
const IDLE_NOTHING = ""
const IDLE_ACTIONS = [IDLE_FLOWERS, IDLE_BEE, IDLE_MAILBOX, IDLE_EASEL, IDLE_MATTIE, IDLE_BABY]

static func host_present(arrival: Arrival, first_visit: bool, carried: bool) -> bool:
	match arrival:
		Arrival.GATEWAY:
			return not first_visit
		Arrival.SKILL_SITE:
			return false
		_:
			return carried

static func mattie_click_clip(arrival: Arrival, first_visit: bool, supply_count: int) -> String:
	if arrival == Arrival.SKILL_SITE:
		return RrkAssets.P4_ENTRANCE_MAT_CLICK_SITE_SOUND
	if not first_visit and supply_count >= LATE_SUPPLIES:
		return RrkAssets.P4_ENTRANCE_MAT_CLICK_FULL_SOUND
	return RrkAssets.P4_ENTRANCE_MAT_CLICK_SOUND

static func baby_click_clip(supply_count: int) -> String:
	if supply_count >= LATE_SUPPLIES:
		return RrkAssets.P4_ENTRANCE_BABY_CLICK_FULL_SOUND
	return RrkAssets.P4_ENTRANCE_BABY_CLICK_SOUND

static func exit_steps(arrival: Arrival, exit: Exit, host_is_present: bool, first_visit: bool) -> Array[String]:
	if exit == Exit.CAMPSITE:
		if arrival == Arrival.SKILL_SITE:
			return ["Goto4B"]
		return []
	if arrival == Arrival.SKILL_SITE:
		return ["BackTo4D"]
	if host_is_present and not first_visit:
		return ["Goto4D", "Goto4D"]
	return ["FastTo4D"]

static func checks_story(arrival: Arrival, exit: Exit) -> bool:
	return arrival == Arrival.GATEWAY and exit == Exit.SKILL_SITE

static func idle_action(draw: int, arrival: Arrival, first_visit: bool, host_is_present: bool) -> String:
	var action: String = IDLE_ACTIONS[draw]
	if action != IDLE_BABY:
		return action
	if first_visit or arrival == Arrival.SKILL_SITE:
		return IDLE_MATTIE
	return IDLE_BABY if host_is_present else IDLE_NOTHING
