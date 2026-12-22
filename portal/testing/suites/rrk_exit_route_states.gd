extends "res://testing/suites/rrk_exit_routes.gd"

const STATES = ["sign_in", "campsite_list", "dance_hall_song", "gateway_first_lines", "trail_walk", "closing_story", "campsite_owl"]

func prepare_state(portal_host: Node, state: String) -> bool:
	module = portal_host.module
	_begin(portal_host)
	_reset_profile()
	var session = module.session
	session.create_profile(DIALOG_PROFILE)
	session.set_active_profile(DIALOG_PROFILE)
	match state:
		"sign_in":
			return _hold("sign_in", 0, RrkSignInScreen)
		"campsite_list":
			if not _hold("campsite", 0, RrkCampsiteScreen):
				return false
			module.flow.base_screen().open_list()
			_step(2)
			return module.flow.top_screen() is RrkSuppliesListScreen
		"campsite_owl":
			return _hold("campsite", 9, RrkCampsiteScreen) and module.flow.base_screen().locked
		"dance_hall_song":
			return _hold("dance_hall", 0, RrkDanceHallScreen) and module.flow.base_screen().choose_song(0)
		"gateway_first_lines":
			if not _hold("gateway", 1, RrkGatewayScreen):
				return false
			var gateway = module.flow.base_screen()
			return _play_gateway(gateway, func(): return gateway.cast.handle != TlcSoundPool.NO_HANDLE)
		"trail_walk":
			session.mark_visited(0)
			return _hold("trail", 1, RrkTrailScreen)
		"closing_story":
			if not _hold("closing", 0, RrkClosingScreen):
				return false
			return ClosingRoutes.reach(module.flow.base_screen(), module.host.sound_pool, state)
	return false

func _hold(screen_name: String, mode: int, screen_script: GDScript) -> bool:
	if not _show(module.replace_screen.bind(screen_name, mode)):
		return false
	_step(2)
	return is_instance_of(module.flow.base_screen(), screen_script)
