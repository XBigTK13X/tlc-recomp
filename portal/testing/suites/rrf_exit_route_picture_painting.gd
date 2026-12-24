extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const WAITING_ROUTE = "picture_painting_waiting"
const HAND_ROUTE = "picture_painting_tool_held"
const STROKE_ROUTE = "picture_painting_mid_stroke"
const FILL_ROUTE = "picture_painting_mid_fill"
const SLOT_NAME_ROUTE = "picture_painting_slot_name"
const FIRST_GREETING_ROUTE = "picture_painting_first_greeting"
const LATER_GREETING_ROUTE = "picture_painting_later_greeting"
const TOUR_ROUTE = "picture_painting_tour"
const FAREWELL_ROUTE = "picture_painting_farewell"
const CHANGE_MOVIE_ROUTE = "picture_painting_hour_movie_slot"
const LEAVE_MOVIE_ROUTE = "picture_painting_hour_movie_leaving"
const BOARD_ROUTE = "picture_painting_board_open"
const QUESTION_ROUTE = "picture_painting_question_open"
const ROUTES = [
	WAITING_ROUTE, HAND_ROUTE, STROKE_ROUTE, FILL_ROUTE, SLOT_NAME_ROUTE, FIRST_GREETING_ROUTE, LATER_GREETING_ROUTE,
	TOUR_ROUTE, FAREWELL_ROUTE, CHANGE_MOVIE_ROUTE, LEAVE_MOVIE_ROUTE, BOARD_ROUTE, QUESTION_ROUTE,
]
const OTHER_ACTIVITY = "missing_notes"
const PROFILE_NAME = "Amy"

static func prepare(module: RrfModule, route: String) -> bool:
	module.session.delete_profile(PROFILE_NAME)
	if not module.session.create_profile(PROFILE_NAME) or not module.session.sign_in(PROFILE_NAME):
		return false
	if route != FIRST_GREETING_ROUTE:
		module.session.clear_first_visit("picture_painting")
	if route in [CHANGE_MOVIE_ROUTE, LEAVE_MOVIE_ROUTE]:
		for ii in 3:
			module.session.count_round(OTHER_ACTIVITY)
	return route in ROUTES

static func reach(module: RrfModule, clock: TlcClock, route: String) -> bool:
	var screen = module.flow.base_screen() as RrfPicturePaintingScreen
	if screen == null:
		return false
	clock.step_ticks(1)
	if route in [FIRST_GREETING_ROUTE, LATER_GREETING_ROUTE]:
		return screen.state == RrfPicturePaintingScreen.State.GREETING
	module.flow.handle_input(EngineTestSupport.key_press(KEY_A))
	match route:
		TOUR_ROUTE:
			_click(module, screen, "pierre")
			return screen.state == RrfPicturePaintingScreen.State.SPEAKING
		FAREWELL_ROUTE:
			_click(module, screen, "exit")
			return screen.state == RrfPicturePaintingScreen.State.FAREWELL
		CHANGE_MOVIE_ROUTE, LEAVE_MOVIE_ROUTE:
			_click(module, screen, "tool_1")
			_click(module, screen, "canvas")
			_click(module, screen, "slot_1" if route == CHANGE_MOVIE_ROUTE else "exit")
			if route == LEAVE_MOVIE_ROUTE:
				_click(module, screen, "exit")
			clock.step_ticks(1)
			return module.flow.top_screen() is RrfHourMovie
		BOARD_ROUTE:
			var chord = EngineTestSupport.key_press(KEY_P)
			chord.ctrl_pressed = true
			module.flow.handle_input(chord)
			clock.step_ticks(1)
			return module.flow.top_screen() is RrfOptionsBoard
		QUESTION_ROUTE:
			module.ask_to_leave()
			clock.step_ticks(1)
			return module.is_asking()
		HAND_ROUTE:
			_click(module, screen, "tool_0")
			return screen.rules.held() == RrfPicturePaintingRules.THIN and screen.hand.actor != null
		STROKE_ROUTE:
			_click(module, screen, "tool_1")
			_click(module, screen, "canvas")
			return screen.canvas.is_stroking
		FILL_ROUTE:
			_click(module, screen, "tool_2")
			_click(module, screen, "canvas")
			clock.step_ticks(1)
			return screen.canvas.is_filling()
		SLOT_NAME_ROUTE:
			_click(module, screen, "slot_1")
			return screen.state == RrfPicturePaintingScreen.State.SPEAKING
	return screen.state == RrfPicturePaintingScreen.State.WAITING

static func _click(module: RrfModule, screen: RrfPicturePaintingScreen, spot: String) -> void:
	module.flow.handle_input(EngineTestSupport.mouse_press(Vector2(screen.hotspots.spot_rect(spot).get_center())))
