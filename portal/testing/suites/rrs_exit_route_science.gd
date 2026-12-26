extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const WAITING_ROUTE = "science_waiting"
const PRESS_ROUTE = "science_press"
const RESULT_ROUTE = "science_result"
const LIST_ROUTE = "science_line"
const READING_ROUTE = "science_reading"
const OPTIONS_ROUTE = "science_options"
const QUIT_ROUTE = "science_quit_question"
const ROUTES = [WAITING_ROUTE, PRESS_ROUTE, RESULT_ROUTE, LIST_ROUTE, READING_ROUTE, OPTIONS_ROUTE, QUIT_ROUTE]
const PLAYER = "Exit Route"
const STEP_MILLISECONDS = 25
const STEP_LIMIT = 20

static func reach(module: RrsModule, clock: TlcClock, route: String) -> bool:
	var session = module.session
	for player_name in session.profile_names():
		session.delete_profile(player_name)
	session.add_player(PLAYER)
	session.world_opened()
	session.record().activity = 0
	module.replace_screen(RrsModule.SCIENCE_SCREEN)
	clock.step_ticks(2)
	var screen = module.flow.base_screen() as RrsScienceScreen
	if screen == null:
		return false
	if route == WAITING_ROUTE:
		return screen.state == RrsScienceScreen.State.WAITING
	if route == LIST_ROUTE:
		clock.advanced.emit(RrsScienceScreen.STEP_MILLISECONDS + STEP_MILLISECONDS)
		return screen.talker.line_queue.is_running()
	if route == READING_ROUTE:
		screen.talker.read_passage(screen.round_state.section())
		return screen.talker.is_reading()
	if route == OPTIONS_ROUTE or route == QUIT_ROUTE:
		var key = EngineTestSupport.key_press(KEY_P if route == OPTIONS_ROUTE else KEY_ESCAPE)
		key.ctrl_pressed = route == OPTIONS_ROUTE
		module.flow.handle_input(key)
		clock.step_ticks(2)
		return not module.flow.overlays().is_empty()
	module.flow.handle_input(EngineTestSupport.key_press(KEY_LEFT))
	if route == PRESS_ROUTE:
		return screen.state == RrsScienceScreen.State.PRESSING
	for ii in STEP_LIMIT:
		if screen.state == RrsScienceScreen.State.SOUNDING:
			return true
		clock.advanced.emit(STEP_MILLISECONDS)
	return false
