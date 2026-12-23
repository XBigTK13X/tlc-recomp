extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const WAITING_ROUTE = "word_problems_waiting"
const ROLL_ROUTE = "word_problems_board_rolling"
const STORY_ROUTE = "word_problems_story"
const SPEAKING_ROUTE = "word_problems_help_line"
const SOLVED_ROUTE = "word_problems_solved"
const FIRST_VISIT_ROUTE = "word_problems_first_visit"
const GREETING_ROUTE = "word_problems_greeting"
const REWARD_ROLL_ROUTE = "word_problems_reward_roll"
const REWARD_SLIDE_ROUTE = "word_problems_reward_clipboard"
const REWARD_PUSH_ROUTE = "word_problems_reward_push"
const HOUR_ROUTE = "word_problems_hour_movie"
const BOARD_ROUTE = "word_problems_under_board"
const QUESTION_ROUTE = "word_problems_under_question"
const REWARD_ROUTES = [REWARD_ROLL_ROUTE, REWARD_SLIDE_ROUTE, REWARD_PUSH_ROUTE, HOUR_ROUTE]
const ROUTES = [WAITING_ROUTE, ROLL_ROUTE, STORY_ROUTE, SPEAKING_ROUTE, SOLVED_ROUTE, FIRST_VISIT_ROUTE, GREETING_ROUTE, REWARD_ROLL_ROUTE, REWARD_SLIDE_ROUTE, REWARD_PUSH_ROUTE, HOUR_ROUTE, BOARD_ROUTE, QUESTION_ROUTE]
const RIGHTS_BEFORE_REWARD = 3
const ROUNDS_BEFORE_HOUR = 3
const OTHER_ACTIVITY = "missing_words"
const PROFILE_NAME = "Amy"
const TICK_LIMIT = 800

static func prepare(module: RrfModule, route: String) -> bool:
	module.session.delete_profile(PROFILE_NAME)
	if not module.session.create_profile(PROFILE_NAME) or not module.session.sign_in(PROFILE_NAME):
		return false
	if route != FIRST_VISIT_ROUTE:
		module.session.clear_first_visit("word_problems")
	if route == HOUR_ROUTE:
		for ii in ROUNDS_BEFORE_HOUR:
			module.session.count_round(OTHER_ACTIVITY)
	return true

static func reach(module: RrfModule, clock: TlcClock, route: String) -> bool:
	var screen = module.flow.base_screen() as RrfWordProblemsScreen
	if screen == null:
		return false
	clock.step_ticks(1)
	match route:
		FIRST_VISIT_ROUTE:
			return screen.state == RrfWordProblemsScreen.State.GREETING and screen.is_first_greeting
		GREETING_ROUTE:
			return screen.state == RrfWordProblemsScreen.State.GREETING
	module.flow.handle_input(EngineTestSupport.key_press(KEY_SPACE))
	match route:
		ROLL_ROUTE:
			return _run(module, clock, func(): return screen.board.things_shown and not screen.board.rolled_in)
		STORY_ROUTE:
			return _run(module, clock, func(): return screen.board.rolled_in) and screen.state == RrfWordProblemsScreen.State.TELLING
	var is_waiting = func(): return screen.state == RrfWordProblemsScreen.State.WAITING
	if not _run(module, clock, is_waiting):
		return false
	match route:
		WAITING_ROUTE:
			return true
		SPEAKING_ROUTE:
			module.flow.handle_input(EngineTestSupport.key_press(KEY_ENTER))
			return screen.state == RrfWordProblemsScreen.State.SPEAKING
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
	if route in REWARD_ROUTES:
		for ii in RIGHTS_BEFORE_REWARD:
			_answer(module, screen)
			if not _run(module, clock, is_waiting):
				return false
	_answer(module, screen)
	match route:
		SOLVED_ROUTE:
			return screen.state == RrfWordProblemsScreen.State.SOLVED
		REWARD_ROLL_ROUTE:
			return _run(module, clock, func(): return screen.board.picture_shown and not screen.board.rolled_in)
		REWARD_SLIDE_ROUTE:
			return _run(module, clock, func(): return screen.clipboard.offset > 0)
		REWARD_PUSH_ROUTE:
			return _run(module, clock, func(): return screen.board.picture_shown and screen.board.shift > 0 and screen.clipboard.offset > 0)
	return _run(module, clock, func(): return module.flow.top_screen() is RrfHourMovie)

static func _answer(module: RrfModule, screen: RrfWordProblemsScreen) -> void:
	for character in str(screen.rules.problem().answer):
		module.flow.handle_input(EngineTestSupport.key_press(KEY_0 + int(character)))
	module.flow.handle_input(EngineTestSupport.key_press(KEY_ENTER))

static func _run(module: RrfModule, clock: TlcClock, condition: Callable) -> bool:
	for ii in TICK_LIMIT:
		if condition.call():
			return true
		for handle in module.host.sound_pool.playing_handles():
			module.host.sound_pool.stop(handle)
		clock.step_ticks(1)
	return false
