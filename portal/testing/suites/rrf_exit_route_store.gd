extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const FIRST_VISIT_ROUTE = "store_first_visit"
const GREETING_ROUTE = "store_greeting"
const WAITING_ROUTE = "store_waiting"
const HINT_ROUTE = "store_hint"
const ENTRY_ROUTE = "store_entry_voice"
const FAREWELL_ROUTE = "store_farewell"
const BOARD_ROUTE = "store_under_board"
const FIRST_ACTIVITY_ROUTE = "store_to_word_problems"
const SECOND_ACTIVITY_ROUTE = "store_to_coin_counter"
const ROUTES = [FIRST_VISIT_ROUTE, GREETING_ROUTE, WAITING_ROUTE, HINT_ROUTE, ENTRY_ROUTE, FAREWELL_ROUTE, BOARD_ROUTE, FIRST_ACTIVITY_ROUTE, SECOND_ACTIVITY_ROUTE]
const PROFILE_NAME = "Amy"

static func prepare(module: RrfModule, route: String) -> bool:
	module.session.delete_profile(PROFILE_NAME)
	if not module.session.create_profile(PROFILE_NAME) or not module.session.sign_in(PROFILE_NAME):
		return false
	if route != FIRST_VISIT_ROUTE:
		module.session.clear_first_visit("store")
	return true

static func reach(module: RrfModule, clock: TlcClock, route: String) -> bool:
	var screen = module.flow.base_screen() as RrfInsideScreen
	if screen == null:
		return false
	match route:
		FIRST_VISIT_ROUTE:
			return screen.is_first_greeting
		GREETING_ROUTE:
			return screen.state == RrfInsideScreen.State.GREETING
	module.flow.handle_input(EngineTestSupport.key_press(KEY_SPACE))
	if screen.state != RrfInsideScreen.State.WAITING:
		return false
	match route:
		HINT_ROUTE:
			_click(module, screen, "papa_bear")
			return screen.state == RrfInsideScreen.State.TALKING
		ENTRY_ROUTE:
			_click(module, screen, "first")
			return screen.state == RrfInsideScreen.State.ENTERING
		FAREWELL_ROUTE:
			_click(module, screen, "exit")
			return screen.state == RrfInsideScreen.State.FAREWELL
		BOARD_ROUTE:
			var chord = EngineTestSupport.key_press(KEY_P)
			chord.ctrl_pressed = true
			module.flow.handle_input(chord)
			clock.step_ticks(1)
			return screen.state == RrfInsideScreen.State.OVERLAY and module.flow.top_screen() is RrfOptionsBoard
		FIRST_ACTIVITY_ROUTE:
			_click(module, screen, "first")
			_click(module, screen, "first")
			clock.step_ticks(1)
			return module.current_screen == "word_problems"
		SECOND_ACTIVITY_ROUTE:
			_click(module, screen, "second")
			_click(module, screen, "second")
			clock.step_ticks(1)
			return module.current_screen == "coin_counter"
	return true

static func _click(module: RrfModule, screen: RrfInsideScreen, spot_name: String) -> void:
	module.flow.handle_input(EngineTestSupport.mouse_press(Vector2(screen.hotspots.spot_rect(spot_name).get_center())))
