extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const WAITING_ROUTE = "missing_notes_waiting"
const OPENING_ROUTE = "missing_notes_opening"
const PLAYING_ROUTE = "missing_notes_playing"
const PRESSED_ROUTE = "missing_notes_pressed"
const WRONG_ROUTE = "missing_notes_wrong_line"
const PRAISE_ROUTE = "missing_notes_praise"
const FIRST_VISIT_ROUTE = "missing_notes_first_visit"
const GREETING_ROUTE = "missing_notes_greeting"
const SPEAKING_ROUTE = "missing_notes_speaking"
const REWARD_ROUTE = "missing_notes_tune_reward"
const HOUR_ROUTE = "missing_notes_hour_movie"
const BOARD_ROUTE = "missing_notes_under_board"
const QUESTION_ROUTE = "missing_notes_under_question"
const ROUTES = [WAITING_ROUTE, OPENING_ROUTE, PLAYING_ROUTE, PRESSED_ROUTE, WRONG_ROUTE, PRAISE_ROUTE, FIRST_VISIT_ROUTE, GREETING_ROUTE, SPEAKING_ROUTE, REWARD_ROUTE, HOUR_ROUTE, BOARD_ROUTE, QUESTION_ROUTE]
const OTHER_ACTIVITY = "missing_words"
const ROUNDS_BEFORE_HOUR = 4
const PROFILE_NAME = "Amy"
const TICK_LIMIT = 800

static func prepare(module: RrfModule, route: String) -> bool:
	module.session.delete_profile(PROFILE_NAME)
	if not module.session.create_profile(PROFILE_NAME) or not module.session.sign_in(PROFILE_NAME):
		return false
	if route != FIRST_VISIT_ROUTE:
		module.session.clear_first_visit("missing_notes")
	if route == HOUR_ROUTE:
		for ii in ROUNDS_BEFORE_HOUR:
			module.session.count_round(OTHER_ACTIVITY)
	return true

static func reach(module: RrfModule, clock: TlcClock, route: String) -> bool:
	var screen = module.flow.base_screen() as RrfMissingNotesScreen
	if screen == null:
		return false
	clock.step_ticks(1)
	match route:
		FIRST_VISIT_ROUTE:
			return screen.state == RrfMissingNotesScreen.State.GREETING and screen.is_first_greeting
		GREETING_ROUTE:
			return screen.state == RrfMissingNotesScreen.State.GREETING
	module.flow.handle_input(EngineTestSupport.key_press(KEY_SPACE))
	match route:
		OPENING_ROUTE:
			return screen.state == RrfMissingNotesScreen.State.PLAYING and screen.talk.is_speaking()
		PLAYING_ROUTE:
			return _run(module, clock, func(): return screen.board.lit_place != RrfMissingNotesRules.NO_PLACE)
	if not _run(module, clock, func(): return screen.state == RrfMissingNotesScreen.State.WAITING):
		return false
	var right = screen.rules.notes()[screen.rules.current()]
	match route:
		PRESSED_ROUTE:
			return _press(module, screen, right)
		WRONG_ROUTE:
			return _press(module, screen, (right + 1) % RrfMissingNotesRules.KEY_COUNT) and _finish_press(clock, screen) and screen.talk.is_speaking()
		PRAISE_ROUTE:
			return _solve(module, clock, screen)
		SPEAKING_ROUTE:
			_click(module, screen, "mat")
			return screen.state == RrfMissingNotesScreen.State.SPEAKING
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
			for phrase in RrfMissingNotesRules.PHRASE_COUNT - 1:
				if not _solve(module, clock, screen) or not _run(module, clock, func(): return screen.state == RrfMissingNotesScreen.State.WAITING):
					return false
			return _solve(module, clock, screen) and screen.rules.phrase() == 0
		HOUR_ROUTE:
			return _solve(module, clock, screen) and _run(module, clock, func(): return module.flow.top_screen() is RrfHourMovie)
	return true

static func _solve(module: RrfModule, clock: TlcClock, screen: RrfMissingNotesScreen) -> bool:
	while screen.state == RrfMissingNotesScreen.State.WAITING:
		if not _press(module, screen, screen.rules.notes()[screen.rules.current()]) or not _finish_press(clock, screen):
			return false
	return screen.state == RrfMissingNotesScreen.State.SOLVED

static func _click(module: RrfModule, screen: RrfMissingNotesScreen, spot: String) -> void:
	var point = screen.hotspots.spot_rect(spot).get_center()
	module.flow.handle_input(EngineTestSupport.mouse_press(Vector2(point)))

static func _press(module: RrfModule, screen: RrfMissingNotesScreen, piano_key: int) -> bool:
	var rect = screen.hotspots.spot_rect("keys")
	for yy in range(rect.position.y, rect.end.y, 3):
		for xx in range(rect.position.x, rect.end.x, 3):
			if screen.board.key_at(Vector2i(xx, yy)) == piano_key:
				module.flow.handle_input(EngineTestSupport.mouse_press(Vector2(xx, yy)))
				return screen.state == RrfMissingNotesScreen.State.PRESSED
	return false

static func _finish_press(clock: TlcClock, screen: RrfMissingNotesScreen) -> bool:
	for ii in TICK_LIMIT:
		if screen.state != RrfMissingNotesScreen.State.PRESSED:
			return true
		clock.step_ticks(1)
	return false

static func _run(module: RrfModule, clock: TlcClock, condition: Callable) -> bool:
	for ii in TICK_LIMIT:
		if condition.call():
			return true
		for handle in module.host.sound_pool.playing_handles():
			module.host.sound_pool.stop(handle)
		clock.step_ticks(1)
	return false
