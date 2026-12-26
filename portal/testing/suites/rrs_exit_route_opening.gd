extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const COMETS_ROUTE = "opening_comets"
const INTRO_ROUTE = "opening_intro"
const OPENS_ROUTE = "opening_opens"
const CUT_ROUTE = "opening_cut"
const MOVIE_ROUTES = [COMETS_ROUTE, INTRO_ROUTE, OPENS_ROUTE]
const ROUTES = [COMETS_ROUTE, INTRO_ROUTE, OPENS_ROUTE, CUT_ROUTE]

static func reach(module: RrsModule, clock: TlcClock, route: String) -> bool:
	var screen = module.flow.base_screen() as RrsOpeningScreen
	if screen == null:
		return false
	var wanted = 1 if route == CUT_ROUTE else MOVIE_ROUTES.find(route)
	while screen.movie_index < wanted:
		clock.step_ticks(1)
		module.flow.handle_input(EngineTestSupport.key_press(KEY_ENTER))
	return screen.movie_index == wanted and screen.movie_player.is_playing()
