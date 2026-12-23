extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const SIGN_IN_ROUTE = "leave_question_sign_in"
const HUB_ROUTE = "leave_question_hub"
const FIRST_VISIT_ROUTE = "leave_question_first_visit"
const OPTIONS_ROUTE = "leave_question_options"
const CLOCK_ROUTE = "leave_question_progress_clock"
const PLACE_ROUTE = "leave_question_place"
const BOX_OPEN_ROUTE = "leave_box_open"
const BOX_CLOSING_ROUTE = "leave_box_closing"
const ROUTES = [SIGN_IN_ROUTE, HUB_ROUTE, FIRST_VISIT_ROUTE, OPTIONS_ROUTE, CLOCK_ROUTE, PLACE_ROUTE, BOX_OPEN_ROUTE, BOX_CLOSING_ROUTE]
const LAUNCHER_ROUTES = [BOX_OPEN_ROUTE, BOX_CLOSING_ROUTE]
const FIRST_SCREENS = {SIGN_IN_ROUTE: "sign_in", CLOCK_ROUTE: "progress_clock", PLACE_ROUTE: "treehouse"}
const PROFILE_NAME = "Amy"
const PRESS_TICKS = 2

static func prepare(module: RrfModule) -> bool:
	module.session.delete_profile(PROFILE_NAME)
	return module.session.create_profile(PROFILE_NAME) and module.session.sign_in(PROFILE_NAME)

static func first_screen(route: String) -> String:
	return FIRST_SCREENS.get(route, "hub")

static func reach(module: RrfModule, clock: TlcClock, route: String) -> bool:
	if route != FIRST_VISIT_ROUTE:
		module.session.clear_first_visit("hub")
	clock.step_ticks(1)
	match route:
		SIGN_IN_ROUTE, HUB_ROUTE, FIRST_VISIT_ROUTE:
			module.handle_back()
		OPTIONS_ROUTE:
			module.show_screen("options")
			clock.step_ticks(1)
			var board = module.flow.top_screen() as RrfOptionsBoard
			if board == null:
				return false
			var spot = board.hotspots.spot_rect(RrfOptionsBoard.QUIT_CHOICE).get_center()
			module.flow.handle_input(EngineTestSupport.mouse_press(Vector2(spot)))
			clock.step_ticks(PRESS_TICKS)
		_:
			module.ask_to_leave()
	clock.step_ticks(1)
	if not module.is_asking():
		return false
	if route == BOX_OPEN_ROUTE:
		return true
	module.flow.handle_input(EngineTestSupport.key_press(KEY_Y))
	return (module.flow.top_screen() as RrfQuestionBox).is_answered
