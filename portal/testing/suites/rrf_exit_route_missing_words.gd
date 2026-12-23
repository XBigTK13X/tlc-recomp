extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const WAITING_ROUTE = "missing_words_waiting"
const CARRYING_ROUTE = "missing_words_carrying"
const WRONG_ROUTE = "missing_words_wrong_speech"
const PHRASE_ROUTE = "missing_words_one_phrase"
const READING_ROUTE = "missing_words_reading"
const TURN_ROUTE = "missing_words_page_turn"
const FIRST_VISIT_ROUTE = "missing_words_first_visit"
const GREETING_ROUTE = "missing_words_greeting"
const REWARD_ROUTE = "missing_words_reward"
const HOUR_ROUTE = "missing_words_hour_movie"
const BOARD_ROUTE = "missing_words_under_board"
const QUESTION_ROUTE = "missing_words_under_question"
const ROUTES = [WAITING_ROUTE, CARRYING_ROUTE, WRONG_ROUTE, PHRASE_ROUTE, READING_ROUTE, TURN_ROUTE, FIRST_VISIT_ROUTE, GREETING_ROUTE, REWARD_ROUTE, HOUR_ROUTE, BOARD_ROUTE, QUESTION_ROUTE]
const LAST_PAGE = 3
const ROUNDS_BEFORE_HOUR = 3
const OTHER_ACTIVITY = "word_blends"
const TICK_LIMIT = 800
const PROFILE_NAME = "Amy"
const EMPTY_POINT = Vector2i(120, 10)

static func prepare(module: RrfModule, route: String) -> bool:
	module.session.delete_profile(PROFILE_NAME)
	if not module.session.create_profile(PROFILE_NAME) or not module.session.sign_in(PROFILE_NAME):
		return false
	module.session.clear_first_visit("treehouse")
	if route != FIRST_VISIT_ROUTE:
		module.session.clear_first_visit("missing_words")
	if route == HOUR_ROUTE:
		for ii in ROUNDS_BEFORE_HOUR:
			module.session.count_round(OTHER_ACTIVITY)
	return true

static func reach(module: RrfModule, clock: TlcClock, route: String) -> bool:
	var screen = module.flow.base_screen() as RrfMissingWordsScreen
	if screen == null:
		return false
	clock.step_ticks(1)
	match route:
		FIRST_VISIT_ROUTE:
			return screen.state == RrfMissingWordsScreen.State.GREETING and screen.is_first_greeting
		GREETING_ROUTE:
			return screen.state == RrfMissingWordsScreen.State.GREETING
	module.flow.handle_input(EngineTestSupport.key_press(KEY_SPACE))
	match route:
		BOARD_ROUTE:
			_pick_up(module, screen, 0)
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
			return _reach_reward(module, clock, screen, route)
		WAITING_ROUTE:
			return screen.state == RrfMissingWordsScreen.State.WAITING
		CARRYING_ROUTE:
			_pick_up(module, screen, 0)
			return screen.rules.carried() == 0
		PHRASE_ROUTE:
			_click(module, screen.page.phrase_ends[0] + Vector2i(-2, -7))
			return screen.state == RrfMissingWordsScreen.State.ONE_PHRASE
		WRONG_ROUTE:
			_place(module, screen, 0, false)
			return screen.state == RrfMissingWordsScreen.State.TALKING
	_place(module, screen, 0, true)
	_place(module, screen, 1, true)
	if screen.state != RrfMissingWordsScreen.State.TALKING:
		return false
	if route == TURN_ROUTE:
		_click(module, EMPTY_POINT)
		return screen.state == RrfMissingWordsScreen.State.TURNING
	return true

static func _reach_reward(module: RrfModule, clock: TlcClock, screen: RrfMissingWordsScreen, route: String) -> bool:
	screen.rules._page = LAST_PAGE
	_place(module, screen, 0, true)
	_place(module, screen, 1, true)
	_click(module, EMPTY_POINT)
	for ii in TICK_LIMIT:
		if screen.state == RrfMissingWordsScreen.State.REWARD:
			break
		clock.step_ticks(1)
	if route == REWARD_ROUTE:
		return screen.state == RrfMissingWordsScreen.State.REWARD
	for ii in TICK_LIMIT:
		if module.flow.top_screen() is RrfHourMovie:
			return true
		for handle in module.host.sound_pool.playing_handles():
			module.host.sound_pool.stop(handle)
		clock.step_ticks(1)
	return false

static func _place(module: RrfModule, screen: RrfMissingWordsScreen, blank: int, is_right: bool) -> void:
	var choices = screen.rules.choices()
	var word = range(choices.size()).filter(func(index): return screen.rules.is_listed(index) and (choices[index].verdicts[blank] == "X") == is_right)[0]
	if screen.state == RrfMissingWordsScreen.State.TALKING:
		_click(module, EMPTY_POINT)
	_pick_up(module, screen, word)
	_click(module, screen.page.blank_rects[blank].get_center())

static func _pick_up(module: RrfModule, screen: RrfMissingWordsScreen, word: int) -> void:
	_click(module, screen.board.list_position(word) + screen.board.pictures[word].get_size() / 2)

static func _click(module: RrfModule, point: Vector2i) -> void:
	module.flow.handle_input(EngineTestSupport.mouse_press(Vector2(point)))
