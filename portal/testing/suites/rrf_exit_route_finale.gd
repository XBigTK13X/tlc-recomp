extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const OPENING_ROUTE = "finale_opening"
const TALKING_ROUTE = "finale_talking"
const CURTAIN_ROUTE = "finale_curtain_opening"
const FILM_ROUTE = "finale_film"
const QUESTION_ROUTE = "finale_question"
const FAREWELL_ROUTE = "finale_farewell"
const ROUTES = [OPENING_ROUTE, TALKING_ROUTE, CURTAIN_ROUTE, FILM_ROUTE, QUESTION_ROUTE, FAREWELL_ROUTE]
const PROFILE_NAME = "Amy"
const TICK_LIMIT = 200

static func prepare(module: RrfModule, route: String) -> bool:
	module.session.delete_profile(PROFILE_NAME)
	if not module.session.create_profile(PROFILE_NAME) or not module.session.sign_in(PROFILE_NAME):
		return false
	if route != OPENING_ROUTE:
		module.session.clear_first_visit("finale")
	return true

static func reach(module: RrfModule, clock: TlcClock, route: String) -> bool:
	var screen = module.flow.base_screen() as RrfFinaleScreen
	if screen == null:
		return false
	if route == OPENING_ROUTE:
		return screen.state == RrfFinaleRules.State.OPENING
	module.flow.handle_input(EngineTestSupport.mouse_press(Vector2.ZERO))
	if route == TALKING_ROUTE:
		var rabbit = RrfAssets.FINALE_REGIONS[RrfFinaleRules.Region.RABBIT]
		module.flow.handle_input(EngineTestSupport.mouse_press(Vector2(rabbit.get_center())))
		return screen.state == RrfFinaleRules.State.TALKING
	if route in [CURTAIN_ROUTE, FILM_ROUTE]:
		var top = RrfAssets.FINALE_REGIONS[RrfFinaleRules.Region.TOP]
		module.flow.handle_input(EngineTestSupport.mouse_press(Vector2(top.get_center())))
		var wanted = RrfFinaleRules.State.CURTAIN_OPENS if route == CURTAIN_ROUTE else RrfFinaleRules.State.FILM
		return _step_until(clock, func(): return screen.state == wanted)
	module.flow.handle_input(EngineTestSupport.key_press(KEY_ESCAPE))
	if not _step_until(clock, func(): return module.is_asking()):
		return false
	if route == QUESTION_ROUTE:
		return true
	module.flow.handle_input(EngineTestSupport.key_press(KEY_Y))
	return _step_until(clock, func(): module.host.sound_pool.stop_all(); return screen.film.player != null)

static func _step_until(clock: TlcClock, condition: Callable) -> bool:
	for ii in TICK_LIMIT:
		if condition.call():
			return true
		clock.step_ticks(1)
	return false
