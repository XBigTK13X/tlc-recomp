extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const CHOOSING_ROUTE = "coin_counter_choosing"
const TALKING_ROUTE = "coin_counter_talking"
const HAND_ROUTE = "coin_counter_hand_moving"
const PAYING_ROUTE = "coin_counter_paying"
const CARRYING_ROUTE = "coin_counter_carrying"
const FIRST_VISIT_ROUTE = "coin_counter_first_visit"
const GREETING_ROUTE = "coin_counter_greeting"
const SHOW_ROUTE = "coin_counter_show"
const PRESENT_ROUTE = "coin_counter_present"
const PICTURE_ROUTE = "coin_counter_picture"
const HOUR_ROUTE = "coin_counter_hour_movie"
const BOARD_ROUTE = "coin_counter_under_board"
const QUESTION_ROUTE = "coin_counter_under_question"
const REWARD_ROUTES = [SHOW_ROUTE, PRESENT_ROUTE, PICTURE_ROUTE, HOUR_ROUTE]
const ROUTES = [CHOOSING_ROUTE, TALKING_ROUTE, HAND_ROUTE, PAYING_ROUTE, CARRYING_ROUTE, FIRST_VISIT_ROUTE, GREETING_ROUTE, SHOW_ROUTE, PRESENT_ROUTE, PICTURE_ROUTE, HOUR_ROUTE, BOARD_ROUTE, QUESTION_ROUTE]
const ROUNDS_BEFORE_HOUR = 3
const OTHER_ACTIVITY = "missing_words"
const PROFILE_NAME = "Amy"
const TICK_LIMIT = 800

static func prepare(module: RrfModule, route: String) -> bool:
	module.session.delete_profile(PROFILE_NAME)
	if not module.session.create_profile(PROFILE_NAME) or not module.session.sign_in(PROFILE_NAME):
		return false
	if route != FIRST_VISIT_ROUTE:
		module.session.clear_first_visit("coin_counter")
	if route == HOUR_ROUTE:
		for ii in ROUNDS_BEFORE_HOUR:
			module.session.count_round(OTHER_ACTIVITY)
	return true

static func reach(module: RrfModule, clock: TlcClock, route: String) -> bool:
	var screen = module.flow.base_screen() as RrfCoinCounterScreen
	if screen == null:
		return false
	clock.step_ticks(1)
	match route:
		FIRST_VISIT_ROUTE:
			return screen.state == RrfCoinCounterScreen.State.GREETING and screen.intro.is_first_visit
		GREETING_ROUTE:
			return screen.state == RrfCoinCounterScreen.State.GREETING
	module.flow.handle_input(EngineTestSupport.key_press(KEY_SPACE))
	if route in REWARD_ROUTES:
		return _reach_reward(module, clock, screen, route)
	match route:
		CHOOSING_ROUTE:
			return screen.state == RrfCoinCounterScreen.State.CHOOSING
		TALKING_ROUTE:
			_click(module, screen, "machine")
			return screen.state == RrfCoinCounterScreen.State.TALKING_CHOOSING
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
	_click(module, screen, "stand_0")
	if route == HAND_ROUTE:
		return _run(module, clock, func(): return screen.hand.is_shown)
	if not _run(module, clock, func(): return screen.state == RrfCoinCounterScreen.State.PAYING):
		return false
	if route == PAYING_ROUTE:
		return true
	for kind in screen.hand.coin_actors.size():
		if screen.rules.coins(kind) == 0:
			continue
		var top_coin = screen.hand.coin_position(kind, screen.rules.coins(kind) - 1)
		module.flow.handle_input(EngineTestSupport.mouse_press(Vector2(top_coin + Vector2i(2, 2))))
		break
	return screen.rules.carried() != RrfCoinCounterRules.NOTHING

static func _reach_reward(module: RrfModule, clock: TlcClock, screen: RrfCoinCounterScreen, route: String) -> bool:
	for stand in screen.board.stand_count():
		_click(module, screen, "stand_%d" % stand)
		if not _run(module, clock, func(): return screen.state == RrfCoinCounterScreen.State.PAYING):
			return false
		_pay_exactly(module, clock, screen)
		var wanted = RrfCoinCounterScreen.State.SHOW if stand == screen.board.stand_count() - 1 else RrfCoinCounterScreen.State.CHOOSING
		if not _run(module, clock, func(): return screen.state == wanted):
			return false
	match route:
		SHOW_ROUTE:
			return screen.reward.phase == RrfCoinCounterReward.Phase.SHOW
		PRESENT_ROUTE:
			return _run(module, clock, func(): return screen.reward.present_actor != null)
		PICTURE_ROUTE:
			return _run(module, clock, func(): return screen.reward.cut.is_shown)
	return _run(module, clock, func(): return module.flow.top_screen() is RrfHourMovie)

static func _pay_exactly(module: RrfModule, clock: TlcClock, screen: RrfCoinCounterScreen) -> void:
	var values: Array = screen.words().table(RrfAssets.TABLE_COIN_COUNTER).values
	var price = screen.rules.price(screen.rules.chosen())
	var best: Array = [[]]
	best.resize(price + 1)
	for kind in values.size():
		for ii in screen.rules.coins(kind):
			for sum in range(price, int(values[kind]) - 1, -1):
				if best[sum] == null and best[sum - int(values[kind])] != null:
					best[sum] = best[sum - int(values[kind])] + [kind]
	for kind in best[price]:
		screen.rules.take(kind)
		_click(module, screen, "slot")
		clock.step_ticks(2)

static func _click(module: RrfModule, screen: RrfCoinCounterScreen, spot: String) -> void:
	module.flow.handle_input(EngineTestSupport.mouse_press(Vector2(screen.hotspots.spot_rect(spot).get_center())))

static func _run(module: RrfModule, clock: TlcClock, condition: Callable) -> bool:
	for ii in TICK_LIMIT:
		if condition.call():
			return true
		for handle in module.host.sound_pool.playing_handles():
			module.host.sound_pool.stop(handle)
		clock.step_ticks(1)
	return false
