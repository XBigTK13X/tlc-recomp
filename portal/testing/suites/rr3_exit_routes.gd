extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const ROUTES = ["escape", "back", "click"]

static func all_routes() -> Array:
	return ROUTES

static func route_for_cycle(cycle_index: int) -> String:
	return ROUTES[cycle_index % ROUTES.size()]

func leave(portal_host: Node, route: String) -> bool:
	var module = portal_host.module
	var clock = portal_host.game_host.clock
	match route:
		"escape":
			module.flow.handle_input(EngineTestSupport.key_press(KEY_ESCAPE))
		"back":
			Portal.handle_back()
			module.flow.handle_input(EngineTestSupport.key_press(KEY_ENTER))
		"click":
			Portal.handle_back()
			var yes_button = module.flow.top_screen().button_spot(Rr3QuestionDialog.YES)
			module.flow.handle_input(EngineTestSupport.mouse_press(Vector2(module.flow.top_screen().hotspots.spot_rect(yes_button).get_center())))
	clock.step_ticks(1)
	return module.flow.base_screen() == null
