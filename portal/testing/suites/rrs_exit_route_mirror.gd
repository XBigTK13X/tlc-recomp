extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const WAITING_ROUTE = "mirror_waiting"
const PRESS_ROUTE = "mirror_press"
const RESULT_ROUTE = "mirror_result"
const DEMONSTRATION_ROUTE = "mirror_demonstration"
const EXPLANATION_ROUTE = "mirror_explanation"
const IDLE_ROUTE = "mirror_idle_line"
const OPTIONS_ROUTE = "mirror_options"
const QUIT_ROUTE = "mirror_quit_question"
const ROUTES = [WAITING_ROUTE, PRESS_ROUTE, RESULT_ROUTE, DEMONSTRATION_ROUTE, EXPLANATION_ROUTE, IDLE_ROUTE, OPTIONS_ROUTE, QUIT_ROUTE]
const PLAYER = "Exit Route"
const STEP_MILLISECONDS = 84
const STEP_LIMIT = 20

static func reach(module: RrsModule, clock: TlcClock, route: String) -> bool:
	var session = module.session
	for player_name in session.profile_names():
		session.delete_profile(player_name)
	session.add_player(PLAYER)
	session.world_opened()
	session.record().finished = 0 if route == DEMONSTRATION_ROUTE else 1
	module.replace_screen("mirror")
	clock.step_ticks(2)
	var screen = module.flow.base_screen() as RrsMirrorScreen
	if screen == null:
		return false
	if route == WAITING_ROUTE:
		return screen.state == RrsMirrorScreen.State.WAITING
	if route == DEMONSTRATION_ROUTE:
		clock.advanced.emit(STEP_MILLISECONDS)
		clock.advanced.emit(STEP_MILLISECONDS)
		return screen.talker.demonstrating and screen.talker.line_queue.is_running()
	if route == EXPLANATION_ROUTE:
		module.flow.handle_input(EngineTestSupport.key_press(KEY_F1))
		return screen.talker.explaining and screen.talker.line_queue.is_running()
	if route == IDLE_ROUTE:
		screen.talker.interrupt()
		screen.talker.count_idle(RrsMirrorTalker.IDLE_MILLISECONDS)
		return screen.talker.line_queue.is_running()
	if route == OPTIONS_ROUTE or route == QUIT_ROUTE:
		var key = EngineTestSupport.key_press(KEY_P if route == OPTIONS_ROUTE else KEY_ESCAPE)
		key.ctrl_pressed = route == OPTIONS_ROUTE
		module.flow.handle_input(key)
		clock.step_ticks(2)
		return not module.flow.overlays().is_empty()
	module.flow.handle_input(EngineTestSupport.key_press(KEY_LEFT))
	if route == PRESS_ROUTE:
		return screen.state == RrsMirrorScreen.State.PRESSING
	for ii in STEP_LIMIT:
		if screen.state == RrsMirrorScreen.State.SOUNDING:
			return true
		clock.advanced.emit(STEP_MILLISECONDS)
	return false
