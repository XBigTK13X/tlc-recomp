extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const ARRIVAL_ROUTE = "world_arrival"
const FIRST_VISIT_ROUTE = "world_first_visit"
const VISITOR_ROUTE = "world_visitor_arrival"
const SAM_LINE_ROUTE = "world_sam_line"
const WALKING_ROUTE = "world_walking"
const NEW_VIEW_ROUTE = "world_new_view"
const DOOR_ROUTE = "world_door"
const ROUTES = [ARRIVAL_ROUTE, FIRST_VISIT_ROUTE, VISITOR_ROUTE, SAM_LINE_ROUTE, WALKING_ROUTE, NEW_VIEW_ROUTE, DOOR_ROUTE]
const PLAYER = "Exit Route"
const STEP_MILLISECONDS = 84
const STEP_LIMIT = 200
const FIRST_DOOR = 1001

static func reach(module: RrsModule, clock: TlcClock, route: String) -> bool:
	var session = module.session
	for player_name in session.profile_names():
		session.delete_profile(player_name)
	session.add_player(PLAYER)
	if route != FIRST_VISIT_ROUTE and route != VISITOR_ROUTE:
		session.world_opened()
	module.replace_screen("world")
	clock.step_ticks(2)
	var screen = module.flow.base_screen() as RrsWorldScreen
	if screen == null:
		return false
	if route == ARRIVAL_ROUTE:
		return screen.state == RrsWorldScreen.State.ARRIVING
	if not _run_until(clock, func(): return screen.state != RrsWorldScreen.State.ARRIVING):
		return false
	match route:
		FIRST_VISIT_ROUTE:
			return screen.state == RrsWorldScreen.State.FIRST_VISIT
		VISITOR_ROUTE:
			screen.click(Vector2i.ZERO)
			return _run_until(clock, func(): return screen.visitor.is_moving())
		SAM_LINE_ROUTE:
			screen.say_sam_line()
			return screen.line_queue.is_running()
		WALKING_ROUTE:
			module.flow.handle_input(EngineTestSupport.key_press(KEY_RIGHT))
			return _run_until(clock, func(): return screen.is_walking)
		NEW_VIEW_ROUTE:
			module.flow.handle_input(EngineTestSupport.key_press(KEY_RIGHT))
			return _run_until(clock, func(): return screen.view != 0)
		DOOR_ROUTE:
			screen._click_region(FIRST_DOOR)
			clock.step_ticks(2)
			return module.flow.base_screen() is RrsPlaceholderScreen
	return false

static func _run_until(clock: TlcClock, condition: Callable) -> bool:
	for ii in STEP_LIMIT:
		if condition.call():
			return true
		clock.advanced.emit(STEP_MILLISECONDS)
	return condition.call()
