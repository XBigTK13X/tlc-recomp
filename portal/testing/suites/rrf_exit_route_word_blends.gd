extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const WAITING_ROUTE = "word_blends_waiting"
const SLIDE_ROUTE = "word_blends_slide"
const ASKING_ROUTE = "word_blends_asking"
const CARRY_ROUTE = "word_blends_carry"
const WRONG_ROUTE = "word_blends_wrong"
const RIGHT_ROUTE = "word_blends_right"
const FIRST_VISIT_ROUTE = "word_blends_first_visit"
const GREETING_ROUTE = "word_blends_greeting"
const REWARD_ROUTE = "word_blends_reward"
const HOUR_ROUTE = "word_blends_hour_movie"
const BOARD_ROUTE = "word_blends_under_board"
const QUESTION_ROUTE = "word_blends_under_question"
const ROUTES = [WAITING_ROUTE, SLIDE_ROUTE, ASKING_ROUTE, CARRY_ROUTE, WRONG_ROUTE, RIGHT_ROUTE, FIRST_VISIT_ROUTE, GREETING_ROUTE, REWARD_ROUTE, HOUR_ROUTE, BOARD_ROUTE, QUESTION_ROUTE]
const ROUNDS_BEFORE_HOUR = 3
const LAST_QUESTION = 3
const OTHER_ACTIVITY = "missing_words"
const PROFILE_NAME = "Amy"
const TICK_LIMIT = 600
const CARRY_STEP = 3
const PLACE_SPOT = "place_%d"

static func prepare(module: RrfModule, route: String) -> bool:
	module.session.delete_profile(PROFILE_NAME)
	if not module.session.create_profile(PROFILE_NAME) or not module.session.sign_in(PROFILE_NAME):
		return false
	module.session.clear_first_visit("treehouse")
	if route != FIRST_VISIT_ROUTE:
		module.session.clear_first_visit("word_blends")
	if route == HOUR_ROUTE:
		for ii in ROUNDS_BEFORE_HOUR:
			module.session.count_round(OTHER_ACTIVITY)
	return true

static func reach(module: RrfModule, clock: TlcClock, route: String) -> bool:
	var screen = module.flow.base_screen() as RrfWordBlendsScreen
	if screen == null:
		return false
	clock.step_ticks(1)
	match route:
		FIRST_VISIT_ROUTE:
			return screen.state == RrfWordBlendsScreen.State.GREETING and screen.is_first_greeting
		GREETING_ROUTE:
			return screen.state == RrfWordBlendsScreen.State.GREETING
	module.flow.handle_input(EngineTestSupport.key_press(KEY_SPACE))
	match route:
		SLIDE_ROUTE:
			return screen.state == RrfWordBlendsScreen.State.COMING_UP
		ASKING_ROUTE:
			return _run(module, clock, func(): return screen.state == RrfWordBlendsScreen.State.ASKING, false)
	if not _run(module, clock, func(): return screen.state == RrfWordBlendsScreen.State.WAITING, true):
		return false
	match route:
		WAITING_ROUTE:
			return true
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
		REWARD_ROUTE, HOUR_ROUTE:
			screen.rules._question = LAST_QUESTION
			_click(module, screen.rules.answer_place())
			if not _run(module, clock, func(): return screen.state == RrfWordBlendsScreen.State.REWARD, true):
				return false
			return route == REWARD_ROUTE or _run(module, clock, func(): return module.flow.top_screen() is RrfHourMovie, true)
	var answer = screen.rules.answer_place()
	var place = answer if route == RIGHT_ROUTE else (answer + 1) % RrfWordBlendsRules.PLACE_COUNT
	_click(module, place)
	match route:
		CARRY_ROUTE:
			return _run(module, clock, func(): return screen.talk.carry.step_index >= CARRY_STEP, true)
		WRONG_ROUTE:
			return screen.state == RrfWordBlendsScreen.State.WRONG
	return screen.state == RrfWordBlendsScreen.State.RIGHT

static func _run(module: RrfModule, clock: TlcClock, condition: Callable, is_finishing_sounds: bool) -> bool:
	for ii in TICK_LIMIT:
		if condition.call():
			return true
		if is_finishing_sounds:
			for handle in module.host.sound_pool.playing_handles():
				module.host.sound_pool.stop(handle)
		clock.step_ticks(1)
	return false

static func _click(module: RrfModule, place: int) -> void:
	var spot = PLACE_SPOT % place
	var region = RrfAssets.WORD_BLENDS_REGIONS.filter(func(entry): return entry.spot == spot)[0]
	module.flow.handle_input(EngineTestSupport.mouse_press(Vector2(region.rect.get_center())))
