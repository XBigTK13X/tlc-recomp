extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const WAIT_ROUTE = "opening_wait"
const COMPANY_LOGO_ROUTE = "opening_company_logo"
const LOGO_ROUTE = "opening_logo"
const COPYRIGHT_ROUTE = "opening_copyright"
const OPENER_ROUTE = "opening_opener"
const ROUTES = [WAIT_ROUTE, COMPANY_LOGO_ROUTE, LOGO_ROUTE, COPYRIGHT_ROUTE, OPENER_ROUTE]
const WAIT_TICKS = 10

static func reach(module: RrfModule, clock: TlcClock, route: String) -> bool:
	var screen = module.flow.base_screen() as RrfOpeningScreen
	if screen == null:
		return false
	if route == WAIT_ROUTE:
		return screen.step == RrfOpeningScreen.Step.FIRST_WAIT
	clock.step_ticks(WAIT_TICKS)
	match route:
		LOGO_ROUTE:
			_press(module)
		COPYRIGHT_ROUTE:
			_press(module)
			screen.movie_player.player.finished.emit()
		OPENER_ROUTE:
			_press(module)
			_press(module)
	var expected = {
		COMPANY_LOGO_ROUTE: RrfOpeningScreen.Step.COMPANY_LOGO,
		LOGO_ROUTE: RrfOpeningScreen.Step.LOGO,
		COPYRIGHT_ROUTE: RrfOpeningScreen.Step.COPYRIGHT,
		OPENER_ROUTE: RrfOpeningScreen.Step.OPENER,
	}
	return screen.step == expected[route]

static func _press(module: RrfModule) -> void:
	module.flow.handle_input(EngineTestSupport.key_press(KEY_A))
