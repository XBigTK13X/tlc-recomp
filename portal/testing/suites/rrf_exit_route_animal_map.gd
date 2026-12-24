extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const FIRST_VISIT_ROUTE = "animal_map_first_visit"
const GREETING_ROUTE = "animal_map_greeting"
const WAITING_ROUTE = "animal_map_waiting"
const WRONG_ROUTE = "animal_map_wrong_line"
const RIGHT_ROUTE = "animal_map_right_line"
const CROOK_ROUTE = "animal_map_crook"
const LAST_LINE_ROUTE = "animal_map_last_line"
const SONG_ROUTE = "animal_map_song"
const FAREWELL_ROUTE = "animal_map_rabbit_walking_off"
const BOARD_ROUTE = "animal_map_under_board"
const INSIDE_ROUTE = "animal_map_to_workshop"
const ROUTES = [FIRST_VISIT_ROUTE, GREETING_ROUTE, WAITING_ROUTE, WRONG_ROUTE, RIGHT_ROUTE, CROOK_ROUTE, LAST_LINE_ROUTE, SONG_ROUTE, FAREWELL_ROUTE, BOARD_ROUTE, INSIDE_ROUTE]
const PROFILE_NAME = "Amy"
const TICK_LIMIT = 800
const CROOK_STEP = 8

static func prepare(module: RrfModule, route: String) -> bool:
	module.session.delete_profile(PROFILE_NAME)
	if not module.session.create_profile(PROFILE_NAME) or not module.session.sign_in(PROFILE_NAME):
		return false
	if route != FIRST_VISIT_ROUTE:
		module.session.clear_first_visit("animal_map")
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
	var game: RrfAnimalMapGame = screen.game
	match route:
		WAITING_ROUTE:
			return true
		SONG_ROUTE:
			_click(module, screen.hotspots.spot_rect("birds").get_center())
			return screen.state == RrfOutsideScreen.State.TALKING
		FAREWELL_ROUTE:
			_click(module, screen.hotspots.spot_rect("exit").get_center() + Vector2i(30, -100))
			return screen.state == RrfOutsideScreen.State.FAREWELL
		BOARD_ROUTE:
			var chord = EngineTestSupport.key_press(KEY_P)
			chord.ctrl_pressed = true
			module.flow.handle_input(chord)
			clock.step_ticks(1)
			return screen.state == RrfOutsideScreen.State.OVERLAY and module.flow.top_screen() is RrfOptionsBoard
	var animal = 1 if route == WRONG_ROUTE else RrfAnimalMapRules.RIGHT_ANIMAL
	_click(module, _point_of(screen, game.board, animal))
	if route in [WRONG_ROUTE, RIGHT_ROUTE]:
		return screen.state == RrfOutsideScreen.State.ANSWERING
	module.flow.handle_input(EngineTestSupport.key_press(KEY_SPACE))
	for ii in TICK_LIMIT:
		if module.current_screen == "workshop":
			return route == INSIDE_ROUTE
		var crook = game.crook
		if route == CROOK_ROUTE and crook.step_index >= CROOK_STEP:
			return true
		if crook != null and crook.step_index == crook.steps.size() - 1:
			if route == LAST_LINE_ROUTE and not module.host.sound_pool.playing_handles().is_empty() and ii > crook.steps.size() + 1:
				return screen.state == RrfOutsideScreen.State.SOLVING
			if route == INSIDE_ROUTE:
				for handle in module.host.sound_pool.playing_handles():
					module.host.sound_pool.stop(handle)
		clock.step_ticks(1)
	return false

static func _point_of(screen: RrfOutsideScreen, board: RrfAnimalMapBoard, animal: int) -> Vector2i:
	var box = board.boxes[animal]
	for yy in range(box.position.y, box.end.y):
		for xx in range(box.position.x, box.end.x):
			var point = Vector2i(xx, yy)
			if board.animal_at(point) == animal and screen.hotspots.spot_at(Vector2(point)) == "background":
				return point
	return box.get_center()

static func _click(module: RrfModule, point: Vector2i) -> void:
	module.flow.handle_input(EngineTestSupport.mouse_press(Vector2(point)))
