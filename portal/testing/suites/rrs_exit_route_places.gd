extends RefCounted

const LINE_ROUTE = "transition_line"
const FALLING_ROUTE = "transition_falling"
const TRANSITION_ROUTES = [LINE_ROUTE, FALLING_ROUTE]
const FALLING_ACTIVITY = -1
const STEP_MILLISECONDS = 125
const FALLING_STEPS = 8
const STEP_LIMIT = 200
const RUNWAY_ENTRANCE_ROUTE = "runway_entrance_line"
const SKILLWAY_ENTRANCE_ROUTE = "skillway_entrance_line"
const HOSTS_CHANGE_ROUTE = "skillway_entrance_hosts_change"
const SCREEN_NAMES = {RUNWAY_ENTRANCE_ROUTE: "runway_entrance", SKILLWAY_ENTRANCE_ROUTE: "skillway_entrance", HOSTS_CHANGE_ROUTE: "skillway_entrance"}
const ROUTES = [LINE_ROUTE, FALLING_ROUTE, RUNWAY_ENTRANCE_ROUTE, SKILLWAY_ENTRANCE_ROUTE, HOSTS_CHANGE_ROUTE]
const PLAYER = "Exit Route"

static func reach(module: RrsModule, clock: TlcClock, route: String) -> bool:
	var session = module.session
	for player_name in session.profile_names():
		session.delete_profile(player_name)
	session.add_player(PLAYER)
	session.world_opened()
	if route in TRANSITION_ROUTES:
		return _reach_transition(module, clock, route)
	module.replace_screen(SCREEN_NAMES[route])
	clock.step_ticks(2)
	var screen = module.flow.base_screen() as RrsEntranceScreen
	if screen == null or not _run_until(clock, func(): return screen.line_queue.current_key != ""):
		return false
	if route != HOSTS_CHANGE_ROUTE:
		return true
	screen.call_sam()
	screen.call_host(RrsSkillwayEntranceScreen.HOST_CUES[1])
	return _run_until(clock, func(): return screen.is_changing)

static func _run_until(clock: TlcClock, condition: Callable) -> bool:
	for ii in STEP_LIMIT:
		if condition.call():
			return true
		clock.advanced.emit(STEP_MILLISECONDS)
	return condition.call()

static func _reach_transition(module: RrsModule, clock: TlcClock, route: String) -> bool:
	if route == FALLING_ROUTE:
		module.session.record().activity = FALLING_ACTIVITY
	module.travel("world" if route == FALLING_ROUTE else "mirror_hall")
	clock.step_ticks(1)
	var transition = module.flow.base_screen() as RrsTransitionScreen
	if transition == null:
		return false
	if route == FALLING_ROUTE:
		for ii in FALLING_STEPS:
			clock.advanced.emit(STEP_MILLISECONDS)
		return not transition.has_left and transition.sequence_actor.state == TlcActor.ActorState.PLAYING
	return not transition.has_left and module.host.sound_pool.is_active(module.sound_handles[transition.sound_key])
