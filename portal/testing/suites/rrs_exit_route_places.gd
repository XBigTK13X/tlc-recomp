extends RefCounted

const TRANSITION_ROUTE = "transition_quiet"
const RUNWAY_ENTRANCE_ROUTE = "runway_entrance_placeholder"
const SKILLWAY_ENTRANCE_ROUTE = "skillway_entrance_placeholder"
const ACTIVITY_ROOM_ROUTE = "activity_room_placeholder"
const SCREEN_NAMES = {TRANSITION_ROUTE: "transition", RUNWAY_ENTRANCE_ROUTE: "runway_entrance", SKILLWAY_ENTRANCE_ROUTE: "skillway_entrance", ACTIVITY_ROOM_ROUTE: "activity_room"}
const ROUTES = [TRANSITION_ROUTE, RUNWAY_ENTRANCE_ROUTE, SKILLWAY_ENTRANCE_ROUTE, ACTIVITY_ROOM_ROUTE]
const PLAYER = "Exit Route"

static func reach(module: RrsModule, clock: TlcClock, route: String) -> bool:
	var session = module.session
	for player_name in session.profile_names():
		session.delete_profile(player_name)
	session.add_player(PLAYER)
	session.world_opened()
	module.replace_screen(SCREEN_NAMES[route])
	clock.step_ticks(2)
	var screen = module.flow.base_screen() as RrsPlaceholderScreen
	return screen != null and screen.screen_name == SCREEN_NAMES[route]
