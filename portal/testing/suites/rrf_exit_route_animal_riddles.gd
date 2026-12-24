extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const WAITING_ROUTE = "animal_riddles_waiting"
const TELLING_ROUTE = "animal_riddles_telling"
const THROW_ROUTE = "animal_riddles_throw"
const CLAW_ROUTE = "animal_riddles_claw"
const FIRST_VISIT_ROUTE = "animal_riddles_first_visit"
const GREETING_ROUTE = "animal_riddles_greeting"
const SHOW_ROUTE = "animal_riddles_button_show"
const SPEAKING_ROUTE = "animal_riddles_speaking"
const REWARD_ROUTE = "animal_riddles_reward"
const LOG_ROUTE = "animal_riddles_log_change"
const HOUR_ROUTE = "animal_riddles_hour_movie"
const BOARD_ROUTE = "animal_riddles_under_board"
const QUESTION_ROUTE = "animal_riddles_under_question"
const ROUTES = [WAITING_ROUTE, TELLING_ROUTE, THROW_ROUTE, CLAW_ROUTE, FIRST_VISIT_ROUTE, GREETING_ROUTE, SHOW_ROUTE, SPEAKING_ROUTE, REWARD_ROUTE, LOG_ROUTE, HOUR_ROUTE, BOARD_ROUTE, QUESTION_ROUTE]
const PROFILE_NAME = "Amy"
const OTHER_ACTIVITY = "missing_words"
const ROUNDS_BEFORE_HOUR = 3
const FIRST_HOLLOW = 228
const HOLLOW_STEP = 105
const TICK_LIMIT = 800

static func prepare(module: RrfModule, route: String) -> bool:
	module.session.delete_profile(PROFILE_NAME)
	if not module.session.create_profile(PROFILE_NAME) or not module.session.sign_in(PROFILE_NAME):
		return false
	if route != FIRST_VISIT_ROUTE and route != SHOW_ROUTE:
		module.session.clear_first_visit("animal_riddles")
	if route == HOUR_ROUTE:
		for ii in ROUNDS_BEFORE_HOUR:
			module.session.count_round(OTHER_ACTIVITY)
	return true

static func reach(module: RrfModule, clock: TlcClock, route: String) -> bool:
	var screen = module.flow.base_screen() as RrfAnimalRiddlesScreen
	if screen == null:
		return false
	clock.step_ticks(1)
	match route:
		FIRST_VISIT_ROUTE:
			return screen.state == RrfAnimalRiddlesScreen.State.GREETING and screen.is_first_greeting
		GREETING_ROUTE:
			return screen.state == RrfAnimalRiddlesScreen.State.GREETING
		SHOW_ROUTE:
			return _run(module, clock, screen, func(): return screen.board.is_button_down())
	module.flow.handle_input(EngineTestSupport.key_press(KEY_SPACE))
	if route == TELLING_ROUTE:
		return screen.state == RrfAnimalRiddlesScreen.State.TELLING
	if not _run(module, clock, screen, func(): return screen.state == RrfAnimalRiddlesScreen.State.WAITING):
		return false
	match route:
		THROW_ROUTE:
			return _run(module, clock, screen, func(): return _press_for_throw(module, screen))
		CLAW_ROUTE:
			return _refuse(module, clock, screen)
		SPEAKING_ROUTE:
			_click(module, screen, "babs")
			return screen.state == RrfAnimalRiddlesScreen.State.SPEAKING
		BOARD_ROUTE:
			var chord = EngineTestSupport.key_press(KEY_P)
			chord.ctrl_pressed = true
			module.flow.handle_input(chord)
			clock.step_ticks(1)
			return module.flow.top_screen() is RrfOptionsBoard
		QUESTION_ROUTE:
			module.ask_to_leave()
			clock.step_ticks(1)
			return module.is_asking()
		REWARD_ROUTE:
			return _solve(module, clock, screen)
		LOG_ROUTE:
			return _solve(module, clock, screen) and _run(module, clock, screen, func(): return not screen.board.next_log_actor.drawn_cels.is_empty())
		HOUR_ROUTE:
			return _solve(module, clock, screen) and _run(module, clock, screen, func(): return module.flow.top_screen() is RrfHourMovie)
	return true

static func _solve(module: RrfModule, clock: TlcClock, screen: RrfAnimalRiddlesScreen) -> bool:
	var column = 0
	for animal in screen.machine.animals():
		animal.hide()
		if animal.fits:
			animal.line = RrfAnimalRiddlesAnimal.LOG_LINE
			animal.position = Vector2i(FIRST_HOLLOW + HOLLOW_STEP * column - animal.width / 2, animal.position.y)
			column += 1
	return _run(module, clock, screen, func(): return screen.state == RrfAnimalRiddlesScreen.State.SOLVED)

static func _refuse(module: RrfModule, clock: TlcClock, screen: RrfAnimalRiddlesScreen) -> bool:
	var parked = screen.machine.animals()[0]
	parked.fits = false
	parked.line = 0
	parked.position = Vector2i(RrfAnimalRiddlesMachine.FLAP_LEFT - parked.width / 2, parked.position.y)
	_click(module, screen, "button_0")
	return _run(module, clock, screen, func(): return parked.claw_step >= 0)

static func _press_for_throw(module: RrfModule, screen: RrfAnimalRiddlesScreen) -> bool:
	for column in RrfAnimalRiddlesMachine.COLUMN_COUNT:
		if screen.board.is_button_down():
			break
		_click(module, screen, "button_" + str(column))
		if screen.machine.animals().any(func(animal): return animal.throw_step >= 0):
			return true
	return false

static func _click(module: RrfModule, screen: RrfAnimalRiddlesScreen, spot: String) -> void:
	var point = screen.hotspots.spot_rect(spot).get_center()
	module.flow.handle_input(EngineTestSupport.mouse_press(Vector2(point)))

static func _run(module: RrfModule, clock: TlcClock, screen: RrfAnimalRiddlesScreen, condition: Callable) -> bool:
	for ii in TICK_LIMIT:
		if condition.call():
			return true
		for handle in module.host.sound_pool.playing_handles():
			if handle != screen.loop_handle:
				module.host.sound_pool.stop(handle)
		clock.step_ticks(1)
	return false
