extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const FIRST_VISIT_ROUTE = "feelings_first_visit"
const GREETING_ROUTE = "feelings_greeting"
const FIRST_QUESTION_ROUTE = "feelings_first_question"
const WAITING_ROUTE = "feelings_waiting"
const WRONG_ROUTE = "feelings_wrong_line"
const RIGHT_ROUTE = "feelings_right_line"
const MOVING_ROUTE = "feelings_hand_moving"
const PAINTING_ROUTE = "feelings_hand_painting"
const SONG_ROUTE = "feelings_song"
const FAREWELL_ROUTE = "feelings_farewell"
const BOARD_ROUTE = "feelings_under_board"
const MOVIE_ROUTE = "feelings_inside_movie"
const INSIDE_ROUTE = "feelings_to_studio"
const ROUTES = [FIRST_VISIT_ROUTE, GREETING_ROUTE, FIRST_QUESTION_ROUTE, WAITING_ROUTE, WRONG_ROUTE, RIGHT_ROUTE, MOVING_ROUTE, PAINTING_ROUTE, SONG_ROUTE, FAREWELL_ROUTE, BOARD_ROUTE, MOVIE_ROUTE, INSIDE_ROUTE]
const PROFILE_NAME = "Amy"
const TICK_LIMIT = 800
const MOVING_STEP = 4
const PAINTING_STEP = 30

static func prepare(module: RrfModule, route: String) -> bool:
	module.session.delete_profile(PROFILE_NAME)
	if not module.session.create_profile(PROFILE_NAME) or not module.session.sign_in(PROFILE_NAME):
		return false
	if route not in [FIRST_VISIT_ROUTE, FIRST_QUESTION_ROUTE]:
		module.session.clear_first_visit("feelings")
	return true

static func reach(module: RrfModule, clock: TlcClock, route: String) -> bool:
	var screen = module.flow.base_screen() as RrfOutsideScreen
	if screen == null:
		return false
	match route:
		FIRST_VISIT_ROUTE:
			return screen.is_first_greeting
		GREETING_ROUTE:
			return screen.state == RrfOutsideScreen.State.GREETING
		FIRST_QUESTION_ROUTE:
			return _speak_until(module, clock, screen, RrfOutsideScreen.State.TALKING)
	module.flow.handle_input(EngineTestSupport.key_press(KEY_SPACE))
	if not _speak_until(module, clock, screen, RrfOutsideScreen.State.WAITING):
		return false
	var game: RrfFeelingsGame = screen.game
	match route:
		WAITING_ROUTE:
			return true
		SONG_ROUTE:
			_click(module, screen.hotspots.spot_rect("birds").get_center())
			return screen.state == RrfOutsideScreen.State.TALKING
		FAREWELL_ROUTE:
			module.flow.handle_input(EngineTestSupport.key_press(KEY_ESCAPE))
			return screen.state == RrfOutsideScreen.State.FAREWELL
		BOARD_ROUTE:
			var chord = EngineTestSupport.key_press(KEY_P)
			chord.ctrl_pressed = true
			module.flow.handle_input(chord)
			clock.step_ticks(1)
			return screen.state == RrfOutsideScreen.State.OVERLAY and module.flow.top_screen() is RrfOptionsBoard
	var wanted = game.rules.wanted_figure()
	var figure = (wanted + 1) % RrfFeelingsRules.FIGURE_COUNT if route == WRONG_ROUTE else wanted
	_click(module, game.board.boxes[figure].get_center())
	if route in [WRONG_ROUTE, RIGHT_ROUTE]:
		return screen.state == RrfOutsideScreen.State.ANSWERING
	module.flow.handle_input(EngineTestSupport.key_press(KEY_SPACE))
	for ii in TICK_LIMIT:
		if route == MOVIE_ROUTE and module.current_screen == "travel":
			return true
		if module.current_screen == "studio":
			return route == INSIDE_ROUTE
		if route == MOVING_ROUTE and game.hand.step_index >= MOVING_STEP:
			return true
		if route == PAINTING_ROUTE and game.hand.step_index >= PAINTING_STEP:
			return true
		if module.current_screen == "travel":
			module.host.movie_player.player.finished.emit()
		clock.step_ticks(1)
	return false

static func _speak_until(module: RrfModule, clock: TlcClock, screen: RrfOutsideScreen, state: int) -> bool:
	for ii in TICK_LIMIT:
		if screen.state == state:
			return true
		for handle in module.host.sound_pool.playing_handles():
			if handle != screen.loop_handle:
				module.host.sound_pool.stop(handle)
		clock.step_ticks(1)
	return false

static func _click(module: RrfModule, point: Vector2i) -> void:
	module.flow.handle_input(EngineTestSupport.mouse_press(Vector2(point)))
