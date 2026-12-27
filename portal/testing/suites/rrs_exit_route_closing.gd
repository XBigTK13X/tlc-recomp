extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const SONG_ROUTE = "closing_mid_song"
const CLOSING_ROUTE = "closing_mid_movie"
const CUT_ROUTE = "closing_after_cut"
const ROOM_ROUTE = "closing_room_question"
const ROUTES = [SONG_ROUTE, CLOSING_ROUTE, CUT_ROUTE, ROOM_ROUTE]
const PLAYER = "Exit Route"
const CLOSING_VIEW = 4

static func reach(module: RrsModule, clock: TlcClock, route: String) -> bool:
	var session = module.session
	for player_name in session.profile_names():
		session.delete_profile(player_name)
	session.add_player(PLAYER)
	if route == SONG_ROUTE:
		module.replace_screen(RrsModule.SONG_SCREEN, 1)
	else:
		session.record().world_view = CLOSING_VIEW
		module.replace_screen(RrsModule.CLOSING_SCREEN)
	clock.step_ticks(1)
	var screen = module.flow.base_screen() as RrsMovieScreen
	if screen == null or not screen.movie_player.is_playing():
		return false
	if route == CUT_ROUTE:
		module.flow.handle_input(EngineTestSupport.key_press(KEY_ENTER))
		return screen.done and module.has_pending_change()
	if route == ROOM_ROUTE:
		module.flow.handle_input(EngineTestSupport.key_press(KEY_ENTER))
		clock.step_ticks(1)
		return module.flow.base_screen() is RrsClosingRoomScreen and module.flow.top_screen() is RrsQuitQuestion
	return true
