class_name RrkLakeEntranceRules
extends RefCounted

const Arrival = RrkEntranceRules.Arrival
const Exit = RrkEntranceRules.Exit

const IDLE_DRAWS = 8
const LENNY_LIMIT = 41
const STEP_MATTIE_LINE = "MattieLine"
const STEP_READER_LINE = "ReaderLine"
const STEP_READER_WAVES = "ReaderWaves"
const STEP_READER_PADDLES = "ReaderPaddles"
const IDLE_MATTIE = "mattie"
const IDLE_SQUIRREL = "squirrel"
const IDLE_READER = "reader"
const IDLE_SNEEZE = "sneeze"
const IDLE_YAWN = "yawn"
const IDLE_TAIL = "tail"
const IDLE_BARREL = "barrel"
const IDLE_PLANT = "plant"
const IDLE_ACTIONS = [IDLE_MATTIE, IDLE_SQUIRREL, IDLE_READER, IDLE_SNEEZE, IDLE_YAWN, IDLE_TAIL, IDLE_BARREL, IDLE_PLANT]

static func host_present(arrival: Arrival, first_visit: bool, carried: bool) -> bool:
	if arrival == Arrival.LEARN:
		return carried
	return arrival == Arrival.GATEWAY and not first_visit

static func mattie_far(arrival: Arrival) -> bool:
	return arrival == Arrival.SKILL_SITE

static func mattie_click_clip(far: bool, first_visit_without_library: bool) -> String:
	if far:
		return RrkAssets.P5_ENTRANCE_MAT_CLICK_FAR_SOUND
	if first_visit_without_library:
		return RrkAssets.P5_ENTRANCE_MAT_CLICK_FIRST_SOUND
	return RrkAssets.P5_ENTRANCE_MAT_CLICK_SOUND

static func exit_steps(far: bool, exit: Exit, host_present: bool) -> Array[String]:
	if exit == Exit.CAMPSITE:
		if far:
			return ["ExitToLeftPos2"]
		if host_present:
			return ["SayBye", STEP_READER_WAVES, "ExitToLeft"]
		return ["ExitToLeft"]
	if far:
		return ["ExitToRightPos2"]
	if host_present:
		return [STEP_READER_LINE, STEP_READER_PADDLES, "ExitToRight"]
	return ["ExitToRight"]

static func learn_steps(far: bool, host_present: bool) -> Array[String]:
	if far:
		return ["GotoLibraryPos2"]
	if host_present:
		return [STEP_MATTIE_LINE, "GotoLibrary"]
	return ["GotoLibrary"]

static func checks_story(far: bool, exit: Exit) -> bool:
	return not far and exit == Exit.SKILL_SITE

static func idle_action(draw: int, far: bool, reader_shown: bool) -> String:
	var action: String = IDLE_ACTIONS[draw]
	if action == IDLE_READER and not reader_shown:
		return ""
	if action == IDLE_TAIL and not far:
		return ""
	return action
