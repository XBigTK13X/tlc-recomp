extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const FIRST_VISIT_ROUTE = "week_days_first_visit"
const GREETING_ROUTE = "week_days_greeting"
const WAITING_ROUTE = "week_days_waiting"
const WRONG_ROUTE = "week_days_wrong_line"
const DIVING_ROUTE = "week_days_turtle_diving"
const SWIMMING_ROUTE = "week_days_turtle_swimming"
const PRAISE_ROUTE = "week_days_praise"
const HOP_ROUTE = "week_days_hop"
const SONG_ROUTE = "week_days_song"
const FAREWELL_ROUTE = "week_days_rabbit_walking_off"
const BOARD_ROUTE = "week_days_under_board"
const INSIDE_ROUTE = "week_days_to_store"
const ROUTES = [FIRST_VISIT_ROUTE, GREETING_ROUTE, WAITING_ROUTE, WRONG_ROUTE, DIVING_ROUTE, SWIMMING_ROUTE, PRAISE_ROUTE, HOP_ROUTE, SONG_ROUTE, FAREWELL_ROUTE, BOARD_ROUTE, INSIDE_ROUTE]
const PROFILE_NAME = "Amy"
const TICK_LIMIT = 800
const HOP_FRAME = 10

static func prepare(module: RrfModule, route: String) -> bool:
	module.session.delete_profile(PROFILE_NAME)
	if not module.session.create_profile(PROFILE_NAME) or not module.session.sign_in(PROFILE_NAME):
		return false
	if route != FIRST_VISIT_ROUTE:
		module.session.clear_first_visit("week_days")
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
	module.flow.handle_input(EngineTestSupport.key_press(KEY_SPACE))
	if screen.state != RrfOutsideScreen.State.WAITING:
		return false
	var game: RrfWeekDaysGame = screen.game
	match route:
		WAITING_ROUTE:
			return true
		SONG_ROUTE:
			_click(module, screen.hotspots.spot_rect("birds").get_center())
			return screen.state == RrfOutsideScreen.State.TALKING
		FAREWELL_ROUTE:
			_click(module, screen.hotspots.spot_rect("exit").get_center() + Vector2i(30, 100))
			return screen.state == RrfOutsideScreen.State.FAREWELL
		BOARD_ROUTE:
			var chord = EngineTestSupport.key_press(KEY_P)
			chord.ctrl_pressed = true
			module.flow.handle_input(chord)
			clock.step_ticks(1)
			return screen.state == RrfOutsideScreen.State.OVERLAY and module.flow.top_screen() is RrfOptionsBoard
	var days = game.rules.missing_days()
	days.sort()
	if route in [WRONG_ROUTE, DIVING_ROUTE]:
		_click(module, game.board.hit_box(days[1]).get_center())
		if route == DIVING_ROUTE:
			clock.step_ticks(2)
			return game.board.is_moving(days[1])
		return screen.state == RrfOutsideScreen.State.TALKING
	for day in days:
		_click(module, game.board.hit_box(day).get_center())
		if route == SWIMMING_ROUTE:
			clock.step_ticks(2)
			return screen.state == RrfOutsideScreen.State.LOCKED
		for ii in TICK_LIMIT:
			if screen.state != RrfOutsideScreen.State.LOCKED:
				break
			clock.step_ticks(1)
	if route == PRAISE_ROUTE:
		return screen.state == RrfOutsideScreen.State.SOLVING and game.hop.frame == 0
	for ii in TICK_LIMIT:
		if module.current_screen == "store":
			return route == INSIDE_ROUTE
		if route == HOP_ROUTE and game.hop.frame >= HOP_FRAME:
			return true
		if game.hop.frame == 0:
			for handle in module.host.sound_pool.playing_handles():
				module.host.sound_pool.stop(handle)
		clock.step_ticks(1)
	return false

static func _click(module: RrfModule, point: Vector2i) -> void:
	module.flow.handle_input(EngineTestSupport.mouse_press(Vector2(point)))
