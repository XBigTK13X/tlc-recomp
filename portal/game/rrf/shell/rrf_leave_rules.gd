class_name RrfLeaveRules
extends RefCounted

enum BackAction { CLOSE, ASK, ROUTE, SCREEN, NOTHING }

const HUB_SCREEN = "hub"
const SCREEN_DECIDES = ["opening", "travel", "hour_movie", "options", "finale"]
const CLOSING = ["remove_name", "sign_in_notice", "progress_picture", "yes_no"]
const ASKING = ["sign_in", "hub"]
const TO_HUB = ["progress_clock"]

static func back_action(screen_name: String) -> Dictionary:
	if SCREEN_DECIDES.has(screen_name):
		return _action(BackAction.SCREEN)
	if CLOSING.has(screen_name):
		return _action(BackAction.CLOSE)
	if ASKING.has(screen_name):
		return _action(BackAction.ASK)
	if TO_HUB.has(screen_name):
		return _action(BackAction.ROUTE, HUB_SCREEN)
	for place in RrfAssets.HUB_PLACE_SCREENS:
		if not RrfAssets.HUB_PLACE_SCREENS[place].has(screen_name):
			continue
		var leads_out = screen_name == place or screen_name == RrfAssets.PLACE_OUTSIDE_SCREENS[place]
		return _action(BackAction.ROUTE, HUB_SCREEN if leads_out else place)
	return _action(BackAction.NOTHING)

static func _action(kind: BackAction, target: String = "") -> Dictionary:
	return {"kind": kind, "target": target}
