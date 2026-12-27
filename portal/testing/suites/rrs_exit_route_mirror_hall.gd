extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const BEFORE_STEP_ROUTE = "mirror_hall_before_step"
const ARRIVAL_ROUTE = "mirror_hall_arrival"
const LINE_ROUTE = "mirror_hall_line"
const PRAISE_ROUTE = "mirror_hall_praise_leaving"
const PLAIN_ROUTE = "mirror_hall_plain_line"
const DOOR_ROUTE = "mirror_hall_door"
const BOARD_ROUTE = "mirror_hall_to_board"
const OPTIONS_ROUTE = "mirror_hall_options"
const QUIT_ROUTE = "mirror_hall_quit_question"
const ROUTES = [BEFORE_STEP_ROUTE, ARRIVAL_ROUTE, LINE_ROUTE, PRAISE_ROUTE, PLAIN_ROUTE, DOOR_ROUTE, BOARD_ROUTE, OPTIONS_ROUTE, QUIT_ROUTE]
const FINISHED_ROUTES = [PRAISE_ROUTE, PLAIN_ROUTE, DOOR_ROUTE]
const PLAYER = "Exit Route"
const STEP_MILLISECONDS = 84
const STEP_LIMIT = 600
const DOOR_POINT = Vector2(460, 250)
const VISITOR_POINT = Vector2(130, 210)

static func reach(module: RrsModule, clock: TlcClock, route: String) -> bool:
	var session = module.session
	for player_name in session.profile_names():
		session.delete_profile(player_name)
	session.add_player(PLAYER)
	session.world_opened()
	if route in FINISHED_ROUTES:
		session.mark_finished()
	module.replace_screen("mirror_hall")
	clock.step_ticks(2)
	var screen = module.flow.base_screen() as RrsMirrorHallScreen
	if screen == null:
		return false
	if route == BEFORE_STEP_ROUTE:
		return not screen.has_stepped
	clock.advanced.emit(STEP_MILLISECONDS)
	match route:
		ARRIVAL_ROUTE:
			return screen.visitor.state == RrsWorldVisitor.State.ARRIVING
		LINE_ROUTE:
			return _advance_until(clock, func(): return screen.talker.line_queue.current_key != "")
		PRAISE_ROUTE:
			return _advance_until(clock, func():
				var queue = screen.talker.line_queue
				if queue.current_key != "":
					module.host.sound_pool.stop(queue.current_handle)
				return screen.visitor.state == RrsWorldVisitor.State.LEAVING)
		PLAIN_ROUTE:
			module.flow.handle_input(EngineTestSupport.mouse_press(VISITOR_POINT))
			return screen.talker.line_queue.current_key != ""
		DOOR_ROUTE:
			module.flow.handle_input(EngineTestSupport.mouse_press(DOOR_POINT))
			clock.step_ticks(2)
			return module.flow.base_screen() is RrsTransitionScreen
		BOARD_ROUTE:
			module.flow.handle_input(EngineTestSupport.mouse_press(VISITOR_POINT))
			clock.step_ticks(2)
			return module.flow.base_screen() is RrsMirrorScreen
		OPTIONS_ROUTE:
			var options = EngineTestSupport.key_press(KEY_P)
			options.ctrl_pressed = true
			module.flow.handle_input(options)
			clock.step_ticks(2)
			return module.flow.top_screen() is RrsOptions
		QUIT_ROUTE:
			module.flow.handle_input(EngineTestSupport.key_press(KEY_ESCAPE))
			clock.step_ticks(2)
			return module.flow.top_screen() is RrsQuitQuestion
	return false

static func _advance_until(clock: TlcClock, condition: Callable) -> bool:
	for ii in STEP_LIMIT:
		if condition.call():
			return true
		clock.advanced.emit(STEP_MILLISECONDS)
	return false
