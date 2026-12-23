extends RefCounted

const OUTBOUND_ROUTE = "travel_outbound"
const INSIDE_ROUTE = "travel_inside"
const HOMEWARD_ROUTE = "travel_homeward"
const HOME_MUSIC_ROUTE = "travel_home_music"
const HOUR_ROUTE = "travel_hour_movie"
const ROUTES = [OUTBOUND_ROUTE, INSIDE_ROUTE, HOMEWARD_ROUTE, HOME_MUSIC_ROUTE, HOUR_ROUTE]
const PROFILE_NAME = "Amy"

static func prepare(module: RrfModule) -> bool:
	module.session.delete_profile(PROFILE_NAME)
	if not module.session.create_profile(PROFILE_NAME) or not module.session.sign_in(PROFILE_NAME):
		return false
	module.session.clear_first_visit("hub")
	return true

static func reach(module: RrfModule, clock: TlcClock, route: String) -> bool:
	match route:
		OUTBOUND_ROUTE:
			module.travel_to("treehouse")
		INSIDE_ROUTE:
			module.travel_inside("studio")
		HOMEWARD_ROUTE, HOME_MUSIC_ROUTE:
			module.travel_home("store", false)
		HOUR_ROUTE:
			for rule in module.session.clock_table.activities:
				module.session.count_round(rule.activity)
				module.session.count_round(rule.activity)
			module.play_hour_movie(func(): pass)
	clock.step_ticks(1)
	if route == HOUR_ROUTE:
		return module.flow.top_screen() is RrfHourMovie
	var screen = module.flow.base_screen() as RrfTravelScreen
	if screen == null or not module.host.movie_player.is_playing():
		return false
	if route != HOME_MUSIC_ROUTE:
		return true
	screen.skip()
	clock.step_ticks(1)
	return module.flow.base_screen() is RrfHubScreen
