extends "res://testing/suites/shell_exit_routes.gd"

const ROUTES = ["hub", "entrance", "sign_in", "activity"]
const ENTRANCE_TICKS_BEFORE_BACK = 40
const PROFILE_NAME = "Stress"
const MATCH_MAT_POINT = Vector2(430, 60)

var module: Rr1Module

static func all_routes() -> Array:
	return ROUTES

static func route_for_cycle(cycle_index: int) -> String:
	return ROUTES[cycle_index % ROUTES.size()]

func leave(portal_host: Node, route: String) -> bool:
	module = portal_host.module
	_begin(portal_host)
	if not module.session.has_profile(PROFILE_NAME):
		module.session.create_profile(PROFILE_NAME)
	module.session.set_active_profile(PROFILE_NAME)
	module.session.control_panel_opened_before = true
	match route:
		"hub":
			_go(module.show_station_hub)
			_step_until(func(): return module.flow.base_screen().hub_state == module.flow.base_screen().HubState.IDLE)
			Portal.handle_back()
		"entrance":
			_go(module.show_entrance)
			_step(ENTRANCE_TICKS_BEFORE_BACK)
			Portal.handle_back()
			_step_until(func(): return _base_is(Rr1Module.SignInScreen))
			Portal.handle_back()
		"sign_in":
			_go(module.show_sign_in)
			Portal.handle_back()
		"activity":
			module.show_activity("match")
			_step(2)
			module.flow.handle_input(EngineTestSupport.key_press(KEY_ESCAPE))
			_step_until(func(): return _base_is(Rr1Module.MatchScreen) and module.flow.base_screen().is_accepting())
			module.flow.handle_input(EngineTestSupport.mouse_press(MATCH_MAT_POINT))
			_step_until(func(): return _top_is(Rr1Module.ControlPanel) and module.flow.top_screen().is_idle())
			_step()
			var panel = module.flow.top_screen()
			var exit_button = panel.current_page().button_with_sheet(Rr1Assets.PANEL_EXIT_BUTTON)
			module.flow.handle_input(EngineTestSupport.mouse_press(Vector2(panel._first_cel_rect(exit_button.actor).get_center())))
	return _confirm_quit(Rr1Module.QuitDialog, Rr1Assets.QUIT_YES_HOTSPOT)

func _module() -> TlcShellModule:
	return module
