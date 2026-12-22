extends RefCounted

const ROUTES = ["reaction_instructions", "reaction_narration", "reaction_auto_wait", "reaction_endings", "reaction_exit"]
const STEP_LIMIT = 40
const State = RrkActionReactionScreen.State

static func reach(screen: RrkActionReactionScreen, pool: TlcSoundPool, route: String) -> bool:
	if route == "reaction_instructions":
		return screen.state == State.INSTRUCTIONS and screen.locked
	pool.stop(screen.handle)
	if route == "reaction_narration":
		return screen.state == State.NARRATING
	for ii in STEP_LIMIT:
		if route == "reaction_auto_wait" and screen.state == State.AUTO_WAIT:
			return true
		if screen.state == State.WAITING:
			if route == "reaction_exit":
				screen.on_hotspot(RrkActionReactionScreen.EXIT_SPOT)
				return screen.leaving
			if screen.rules.after() == RrkActionReactionRules.After.ENDINGS:
				return route == "reaction_endings"
			screen.on_hotspot(RrkActionReactionScreen.PICTURE_SPOT)
		elif screen.state == State.AUTO_WAIT:
			screen.advance_animation(RrkAssets.P2_REACTION_AUTO_MILLISECONDS)
		else:
			pool.stop(screen.handle)
	return false
