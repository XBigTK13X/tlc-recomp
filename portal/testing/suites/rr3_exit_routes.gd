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
			clock.step_ticks(1)
		"back":
			Portal.handle_back()
		"click":
			module.flow.handle_input(EngineTestSupport.mouse_press(Vector2(TlcStage.NATIVE_SIZE) / 2))
			clock.step_ticks(1)
	return module.flow.base_screen() == null
