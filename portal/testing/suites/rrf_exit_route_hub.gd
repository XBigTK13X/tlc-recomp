extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const GREETING_ROUTE = "hub_greeting"
const FIRST_VISIT_ROUTE = "hub_first_visit"
const WAITING_ROUTE = "hub_waiting"
const HINT_ROUTE = "hub_hint"
const FAREWELL_ROUTE = "hub_farewell"
const OPTIONS_ROUTE = "hub_options_pressed"
const ROUTES = [GREETING_ROUTE, FIRST_VISIT_ROUTE, WAITING_ROUTE, HINT_ROUTE, FAREWELL_ROUTE, OPTIONS_ROUTE]
const PROFILE_NAME = "Amy"

static func prepare(module: RrfModule, route: String) -> bool:
	module.session.delete_profile(PROFILE_NAME)
	if not module.session.create_profile(PROFILE_NAME) or not module.session.sign_in(PROFILE_NAME):
		return false
	if route != FIRST_VISIT_ROUTE:
		module.session.clear_first_visit("hub")
	return true

static func reach(module: RrfModule, clock: TlcClock, route: String) -> bool:
	var screen = module.flow.base_screen() as RrfHubScreen
	if screen == null:
		return false
	match route:
		GREETING_ROUTE:
			return screen.state == RrfHubScreen.State.GREETING
		FIRST_VISIT_ROUTE:
			return screen.is_first_greeting
	_press(module, KEY_SPACE)
	if screen.state != RrfHubScreen.State.WAITING:
		return false
	match route:
		HINT_ROUTE:
			_click(module, "mouse")
			return screen.state == RrfHubScreen.State.HINT
		FAREWELL_ROUTE:
			_click(module, "treehouse")
			return screen.state == RrfHubScreen.State.FAREWELL
		OPTIONS_ROUTE:
			_click(module, "options")
			clock.step_ticks(1)
			return screen.state == RrfHubScreen.State.OPENING_OPTIONS
	return true

static func _press(module: RrfModule, keycode: Key) -> void:
	module.flow.handle_input(EngineTestSupport.key_press(keycode))

static func _click(module: RrfModule, spot_name: String) -> void:
	var screen = module.flow.base_screen()
	module.flow.handle_input(EngineTestSupport.mouse_press(Vector2(screen.hotspots.spot_rect(spot_name).get_center())))
