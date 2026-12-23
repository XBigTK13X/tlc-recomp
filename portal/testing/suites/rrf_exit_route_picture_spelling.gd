extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const FIRST_VISIT_ROUTE = "picture_spelling_first_visit"
const GREETING_ROUTE = "picture_spelling_greeting"
const WAITING_ROUTE = "picture_spelling_waiting"
const SONG_ROUTE = "picture_spelling_song"
const WRONG_ROUTE = "picture_spelling_wrong_answer"
const RIGHT_ROUTE = "picture_spelling_right_answer"
const EFFECT_ROUTE = "picture_spelling_solving_effect"
const WAY_IN_ROUTE = "picture_spelling_solving_way_in"
const RABBIT_ROUTE = "picture_spelling_solving_rabbit"
const HIDDEN_ROUTE = "picture_spelling_solving_hidden"
const BOARD_ROUTE = "picture_spelling_under_board"
const INSIDE_ROUTE = "picture_spelling_to_treehouse"
const ROUTES = [FIRST_VISIT_ROUTE, GREETING_ROUTE, WAITING_ROUTE, SONG_ROUTE, WRONG_ROUTE, RIGHT_ROUTE, EFFECT_ROUTE, WAY_IN_ROUTE, RABBIT_ROUTE, HIDDEN_ROUTE, BOARD_ROUTE, INSIDE_ROUTE]
const PROFILE_NAME = "Amy"
const PLATES = ["letter_1", "letter_2", "letter_3"]
const TICK_LIMIT = 800

static func prepare(module: RrfModule, route: String) -> bool:
	module.session.delete_profile(PROFILE_NAME)
	if not module.session.create_profile(PROFILE_NAME) or not module.session.sign_in(PROFILE_NAME):
		return false
	if route != FIRST_VISIT_ROUTE:
		module.session.clear_first_visit("picture_spelling")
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
	match route:
		WAITING_ROUTE:
			return true
		SONG_ROUTE:
			_click(module, screen, "singer")
			return screen.state == RrfOutsideScreen.State.TALKING
		BOARD_ROUTE:
			var chord = EngineTestSupport.key_press(KEY_P)
			chord.ctrl_pressed = true
			module.flow.handle_input(chord)
			clock.step_ticks(1)
			return screen.state == RrfOutsideScreen.State.OVERLAY and module.flow.top_screen() is RrfOptionsBoard
	var game: RrfPictureSpellingGame = screen.game
	var wants_right = route != WRONG_ROUTE
	_click(module, screen, PLATES[range(3).filter(func(plate): return game.rules.is_right(plate) == wants_right)[0]])
	if route in [WRONG_ROUTE, RIGHT_ROUTE]:
		return screen.state == RrfOutsideScreen.State.ANSWERING
	for ii in TICK_LIMIT:
		if module.current_screen == "treehouse":
			return route == INSIDE_ROUTE
		if _is_at(screen, route):
			return true
		if screen.state == RrfOutsideScreen.State.ANSWERING:
			for handle in module.host.sound_pool.playing_handles():
				module.host.sound_pool.stop(handle)
		clock.step_ticks(1)
	return false

static func _is_at(screen: RrfOutsideScreen, route: String) -> bool:
	if route == INSIDE_ROUTE or screen.state != RrfOutsideScreen.State.SOLVING:
		return false
	var items: Array = screen.talk.queue._items
	var board_stands = not screen.game.board.plates.is_empty()
	match route:
		EFFECT_ROUTE:
			return board_stands
		WAY_IN_ROUTE:
			return not board_stands and not items.is_empty() and items[0] is RrfQueueAnimation
		RABBIT_ROUTE:
			return not items.is_empty() and items[0] is RrfQueueClip
	return items.is_empty()

static func _click(module: RrfModule, screen: RrfOutsideScreen, spot_name: String) -> void:
	module.flow.handle_input(EngineTestSupport.mouse_press(Vector2(screen.hotspots.spot_rect(spot_name).get_center())))
