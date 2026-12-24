extends "res://testing/suites/rrf_exit_routes.gd"

const STATES = ["sign_in_typing", "hub_greeting", "travel_outbound", "options_menu", "picture_painting_mid_stroke", "missing_notes_playing", "finale_film"]
func prepare_state(portal_host: Node, state: String) -> bool:
	module = portal_host.module
	_begin(portal_host)
	match state:
		"sign_in_typing":
			_go(module.replace_screen.bind("sign_in"))
			var sign_in = module.flow.base_screen() as RrfSignInScreen
			if sign_in == null:
				return false
			module.flow.handle_input(EngineTestSupport.key_press(KEY_Z))
			return sign_in.roster.has_pending()
		"hub_greeting":
			return HubRoutes.prepare(module, state) and _show_screen("hub") and HubRoutes.reach(module, clock, state)
		"travel_outbound":
			return TravelRoutes.prepare(module) and _show_screen("hub") and TravelRoutes.reach(module, clock, state)
		"options_menu":
			return OptionsRoutes.prepare(module) and _show_screen("hub") and OptionsRoutes.reach(module, clock, state)
		"picture_painting_mid_stroke":
			return PicturePaintingRoutes.prepare(module, state) and _show_screen("picture_painting") and PicturePaintingRoutes.reach(module, clock, state)
		"missing_notes_playing":
			return MissingNotesRoutes.prepare(module, state) and _show_screen("missing_notes") and MissingNotesRoutes.reach(module, clock, state)
		"finale_film":
			return FinaleRoutes.prepare(module, state) and _show_screen("finale") and FinaleRoutes.reach(module, clock, state)
	return false

func _show_screen(screen_name: String) -> bool:
	_go(module.replace_screen.bind(screen_name))
	return true
