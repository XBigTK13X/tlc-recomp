class_name Rr3MainMenuRules
extends RefCounted

const PRINTING_PRESS = "printing_press"
const NOT_READY = "not_ready"
const PICK_KEYS = [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5]

static func finished_stories(session: Rr3Session) -> Array:
	return Rr3Session.ACTIVITIES.map(func(activity): return session.is_finished(session.active_profile, activity))

static func press_ready(finished: Array) -> bool:
	return not finished.has(false)

static func pick(index: int, finished: Array) -> String:
	if index < Rr3Session.ACTIVITIES.size():
		return Rr3Session.ACTIVITIES[index]
	return PRINTING_PRESS if press_ready(finished) else NOT_READY

static func missing_stories(finished: Array) -> Array:
	var missing = []
	for ii in finished.size():
		if not finished[ii]:
			missing.append(ii)
	return missing

static func missing_lines(finished: Array) -> Array:
	var missing = missing_stories(finished)
	if missing.is_empty():
		return []
	var lines = [Rr3Assets.PRESS_NOT_READY_INTRO_SOUND]
	for ii in missing:
		lines.append(Rr3Assets.PRESS_NOT_READY_MISSING_SOUNDS[ii])
	return lines
