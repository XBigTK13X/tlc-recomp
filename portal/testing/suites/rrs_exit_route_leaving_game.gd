extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const OPEN_ROUTE = "quit_question_open"
const FAREWELL_ROUTE = "quit_question_farewell"
const OPTIONS_ROUTE = "quit_question_over_options"
const BEZEL_ROUTE = "quit_question_after_bezel"
const ROUTES = [OPEN_ROUTE, FAREWELL_ROUTE, OPTIONS_ROUTE, BEZEL_ROUTE]
const PLAYER = "Exit Route"
const SLIDE_MILLISECONDS = 34
const SLIDE_STEPS = 8

static func reach(module: RrsModule, clock: TlcClock, route: String) -> bool:
	var session = module.session
	for player_name in session.profile_names():
		session.delete_profile(player_name)
	session.add_player(PLAYER)
	session.world_opened()
	module.replace_screen("tower_room")
	clock.step_ticks(2)
	if route == OPTIONS_ROUTE:
		module.show_screen("options")
		clock.step_ticks(2)
	elif route == BEZEL_ROUTE:
		module.show_screen("bezel")
		clock.step_ticks(2)
		for ii in SLIDE_STEPS:
			clock.advanced.emit(SLIDE_MILLISECONDS)
	_key(module, KEY_ESCAPE)
	if route == BEZEL_ROUTE:
		for ii in SLIDE_STEPS:
			clock.advanced.emit(SLIDE_MILLISECONDS)
	clock.step_ticks(2)
	var question = module.flow.top_screen() as RrsQuitQuestion
	if question == null:
		return false
	match route:
		OPTIONS_ROUTE:
			return module.flow.overlays().size() == 2
		BEZEL_ROUTE:
			return module.flow.overlays().size() == 1
		FAREWELL_ROUTE:
			_key(module, KEY_Y)
			return question.hotspots.input_locked and module.host.sound.is_playing_key(question.goodbye_line)
	return true

static func _key(module: RrsModule, keycode: Key) -> void:
	module.flow.handle_input(EngineTestSupport.key_press(keycode))
