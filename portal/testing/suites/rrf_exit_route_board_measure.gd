extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const WAITING_ROUTE = "board_measure_waiting"
const ORDERING_ROUTE = "board_measure_ordering"
const BLOCK_ROUTE = "board_measure_carrying_block"
const BOARD_ROUTE = "board_measure_carrying_board"
const WRONG_ROUTE = "board_measure_wrong_board"
const BUILDING_ROUTE = "board_measure_building"
const FIRST_VISIT_ROUTE = "board_measure_first_visit"
const GREETING_ROUTE = "board_measure_greeting"
const TIP_ROUTE = "board_measure_tip"
const SPEAKING_ROUTE = "board_measure_speaking"
const PUSH_ROUTE = "board_measure_push"
const HOUR_ROUTE = "board_measure_hour_movie"
const OPTIONS_ROUTE = "board_measure_under_board"
const QUESTION_ROUTE = "board_measure_under_question"
const ROUTES = [WAITING_ROUTE, ORDERING_ROUTE, BLOCK_ROUTE, BOARD_ROUTE, WRONG_ROUTE, BUILDING_ROUTE, FIRST_VISIT_ROUTE, GREETING_ROUTE, TIP_ROUTE, SPEAKING_ROUTE, PUSH_ROUTE, HOUR_ROUTE, OPTIONS_ROUTE, QUESTION_ROUTE]
const PROFILE_NAME = "Amy"
const OTHER_ACTIVITY = "missing_words"
const ROUNDS_FOR_HOUR = 4
const TICK_LIMIT = 800

static func prepare(module: RrfModule, route: String) -> bool:
	module.session.delete_profile(PROFILE_NAME)
	if not module.session.create_profile(PROFILE_NAME) or not module.session.sign_in(PROFILE_NAME):
		return false
	if route != FIRST_VISIT_ROUTE and route != TIP_ROUTE:
		module.session.clear_first_visit("board_measure")
	if route == HOUR_ROUTE:
		for ii in ROUNDS_FOR_HOUR:
			module.session.count_round(OTHER_ACTIVITY)
	return true

static func reach(module: RrfModule, clock: TlcClock, route: String) -> bool:
	var screen = module.flow.base_screen() as RrfBoardMeasureScreen
	if screen == null:
		return false
	clock.step_ticks(1)
	if route == FIRST_VISIT_ROUTE or route == GREETING_ROUTE:
		return screen.state == RrfBoardMeasureScreen.State.GREETING
	if route != TIP_ROUTE:
		module.flow.handle_input(EngineTestSupport.key_press(KEY_SPACE))
	if route == ORDERING_ROUTE:
		return screen.state == RrfBoardMeasureScreen.State.ORDERING
	if not _run(module, clock, screen, func(): return screen.state == RrfBoardMeasureScreen.State.WAITING):
		return false
	match route:
		BLOCK_ROUTE:
			_click(module, screen, "block_" + str(screen.rules.unit()))
			return screen.rules.has_block()
		BOARD_ROUTE:
			_click(module, screen, "rack_0")
			return screen.rules.carried_board() == 0
		WRONG_ROUTE:
			return _deliver(module, screen, false) and screen.state == RrfBoardMeasureScreen.State.BUSY
		BUILDING_ROUTE:
			return _deliver(module, screen, true) and screen.state == RrfBoardMeasureScreen.State.BUILDING
		TIP_ROUTE:
			_click(module, screen, "block_" + str(screen.rules.unit()))
			return screen.state == RrfBoardMeasureScreen.State.BUSY
		SPEAKING_ROUTE:
			_click(module, screen, "rabbit")
			return screen.state == RrfBoardMeasureScreen.State.SPEAKING
		PUSH_ROUTE:
			screen.scene.built = RrfBoardMeasureRules.BOARDS_PER_PROJECT - 1
			return _deliver(module, screen, true) and _run(module, clock, screen, func(): return screen.scene.project_actor.base_position.x > 0)
		HOUR_ROUTE:
			return _deliver(module, screen, true) and _run(module, clock, screen, func(): return module.flow.top_screen() is RrfHourMovie)
		OPTIONS_ROUTE:
			var chord = EngineTestSupport.key_press(KEY_P)
			chord.ctrl_pressed = true
			module.flow.handle_input(chord)
			clock.step_ticks(1)
			return module.flow.top_screen() is RrfOptionsBoard
		QUESTION_ROUTE:
			module.ask_to_leave()
			clock.step_ticks(1)
			return module.is_asking()
	return true

static func _deliver(module: RrfModule, screen: RrfBoardMeasureScreen, asked: bool) -> bool:
	var slot = 0
	while screen.rules.boards()[slot].is_asked != asked:
		slot += 1
	var block_spot = "block_" + str(screen.rules.unit())
	_click(module, screen, block_spot)
	while not screen.rules.is_covered(slot):
		_click(module, screen, "rack_" + str(slot))
	_click(module, screen, block_spot)
	_click(module, screen, "rack_" + str(slot))
	_click(module, screen, "building")
	return screen.rules.delivered() == slot

static func _click(module: RrfModule, screen: RrfBoardMeasureScreen, spot: String) -> void:
	var point = screen.hotspots.spot_rect(spot).get_center()
	module.flow.handle_input(EngineTestSupport.mouse_press(Vector2(point)))

static func _run(module: RrfModule, clock: TlcClock, screen: RrfBoardMeasureScreen, condition: Callable) -> bool:
	for ii in TICK_LIMIT:
		if condition.call():
			return true
		for handle in module.host.sound_pool.playing_handles():
			if handle != screen.music_handle:
				module.host.sound_pool.stop(handle)
		clock.step_ticks(1)
	return false
