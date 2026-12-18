class_name RrkLeaveRules
extends RefCounted

const LAST_SKIPPABLE_INTRO_STAGE = 8
const OWN_BACK_PATH_SCREENS = ["gateway", "entrance", "play_and_learn", "skill_site"]

enum Answer { YES, NO, NONE }

static func answer(keycode: Key) -> Answer:
	match keycode:
		KEY_Y:
			return Answer.YES
		KEY_N, KEY_ESCAPE:
			return Answer.NO
	return Answer.NONE

static func back_action(screen_name: String, state: Dictionary = {}) -> Dictionary:
	if state.get("modal", false):
		return _action("modal")
	match screen_name:
		"intro":
			if int(state.get("stage", 1)) <= LAST_SKIPPABLE_INTRO_STAGE:
				return _action("goto", "sign_in")
			return _action("ignore")
		"sign_in", "campsite":
			return _action("ignore") if state.get("locked", false) else _action("push_quit", "quit_box")
		"sign_in_remove", "quit_box":
			return _action("answer", "no")
		"sign_in_replay":
			return _action("answer", "right_button")
		"practice":
			return _action("goto", "sign_in")
		"supplies_list", "level_set":
			return _action("pop")
		"pop":
			return _action("close_pad")
		"pop_education":
			return _action("done")
		"progress":
			if state.get("page", "hub") == "hub":
				return _action("goto", "campsite", 12)
			return _action("done")
		"dance_hall":
			return _action("goto", "campsite", 13)
		"team_screen":
			return _action("goto", "sign_in")
		"gateway", "entrance", "play_and_learn", "skill_site":
			if state.get("own_back", false):
				return _action("own_back")
			return _action("push_quit", "quit_box")
	return _action("ignore")

static func _action(kind: String, target = "", mode: int = 0) -> Dictionary:
	return {"kind": kind, "target": target, "mode": mode}
