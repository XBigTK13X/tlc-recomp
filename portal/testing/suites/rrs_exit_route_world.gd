extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const ARRIVAL_ROUTE = "world_arrival"
const FIRST_VISIT_ROUTE = "world_first_visit"
const VISITOR_ROUTE = "world_visitor_arrival"
const SAM_LINE_ROUTE = "world_sam_line"
const WALKING_ROUTE = "world_walking"
const NEW_VIEW_ROUTE = "world_new_view"
const DOOR_ROUTE = "world_door"
const ROOM_ARRIVAL_ROUTE = "room_visitor_arrival"
const ROOM_LINE_ROUTE = "room_introduction"
const ROOM_BURST_ROUTE = "room_reward_burst"
const ROOM_FLIGHT_ROUTE = "room_reward_flight"
const TOWER_WAITING_ROUTE = "tower_waiting"
const TOWER_CRACKS_ROUTE = "tower_cracks"
const TOWER_QUESTION_ROUTE = "tower_question_after_song"
const ROOM_ROUTES = [ROOM_ARRIVAL_ROUTE, ROOM_LINE_ROUTE, ROOM_BURST_ROUTE, ROOM_FLIGHT_ROUTE]
const TOWER_ROUTES = [TOWER_WAITING_ROUTE, TOWER_CRACKS_ROUTE, TOWER_QUESTION_ROUTE]
const ROUTES = [ARRIVAL_ROUTE, FIRST_VISIT_ROUTE, VISITOR_ROUTE, SAM_LINE_ROUTE, WALKING_ROUTE, NEW_VIEW_ROUTE, DOOR_ROUTE] + ROOM_ROUTES + TOWER_ROUTES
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
	if route in ROOM_ROUTES:
		return _reach_room(module, clock, route)
	if route in TOWER_ROUTES:
		return _reach_tower(module, clock, route)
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
			return module.flow.base_screen() is RrsTransitionScreen
	return false

static func _reach_room(module: RrsModule, clock: TlcClock, route: String) -> bool:
	if route in [ROOM_BURST_ROUTE, ROOM_FLIGHT_ROUTE]:
		module.session.mark_finished()
	module.replace_screen("activity_room")
	clock.step_ticks(2)
	var screen = module.flow.base_screen() as RrsActivityRoomScreen
	if screen == null:
		return false
	match route:
		ROOM_ARRIVAL_ROUTE:
			return _run_until(clock, func(): return screen.visitor.is_moving())
		ROOM_LINE_ROUTE:
			return _run_until(clock, func(): return screen.talker.line_queue.current_key != "")
		ROOM_BURST_ROUTE:
			return _run_until(clock, func(): return screen.reward.phase == RrsRoomReward.Phase.BURST)
	if not _run_until(clock, func(): return screen.reward.phase == RrsRoomReward.Phase.LINE):
		return false
	screen.click(Vector2i.ZERO)
	clock.advanced.emit(STEP_MILLISECONDS)
	return screen.reward.phase == RrsRoomReward.Phase.FLIGHT

static func _reach_tower(module: RrsModule, clock: TlcClock, route: String) -> bool:
	if route == TOWER_QUESTION_ROUTE:
		module.replace_screen("song", 1)
		clock.step_ticks(2)
		module.flow.handle_input(EngineTestSupport.key_press(KEY_ESCAPE))
	else:
		module.replace_screen("tower_room")
	clock.step_ticks(2)
	var screen = module.flow.base_screen() as RrsTowerRoomScreen
	if screen == null:
		return false
	if route == TOWER_QUESTION_ROUTE:
		return module.flow.top_screen() is RrsQuitQuestion
	clock.advanced.emit(STEP_MILLISECONDS)
	if route == TOWER_CRACKS_ROUTE:
		screen.break_floor()
		clock.advanced.emit(STEP_MILLISECONDS)
		return screen.cracks.state == TlcActor.ActorState.PLAYING
	return not screen.is_locked

static func _run_until(clock: TlcClock, condition: Callable) -> bool:
	for ii in STEP_LIMIT:
		if condition.call():
			return true
		clock.advanced.emit(STEP_MILLISECONDS)
	return condition.call()
