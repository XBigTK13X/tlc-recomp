extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const WELCOME_ROUTE = "sign_in_welcome"
const LIST_ROUTE = "sign_in_list"
const TYPING_ROUTE = "sign_in_typing"
const QUIT_ROUTE = "sign_in_quit_box"
const REMOVE_ROUTE = "sign_in_remove_box"
const NOTICE_ROUTE = "sign_in_notice_box"
const CLOSING_ROUTE = "sign_in_box_closing"
const ROUTES = [WELCOME_ROUTE, LIST_ROUTE, TYPING_ROUTE, QUIT_ROUTE, REMOVE_ROUTE, NOTICE_ROUTE, CLOSING_ROUTE]
const BOX_TICKS = 2
const PLAYER_LIMIT = 99

static func prepare(module: RrfModule) -> bool:
	for ii in PLAYER_LIMIT:
		module.session.create_profile(ShellTestSupport.numbered_name(ii))
	return module.session.profile_count() == PLAYER_LIMIT

static func reach(module: RrfModule, clock: TlcClock, route: String) -> bool:
	var screen = module.flow.base_screen() as RrfSignInScreen
	if screen == null:
		return false
	match route:
		WELCOME_ROUTE:
			return screen.welcome_handle != TlcSoundPool.NO_HANDLE
		LIST_ROUTE:
			_press(module, KEY_DOWN)
			return not screen.roster.has_pending()
		TYPING_ROUTE:
			module.session.delete_profile(ShellTestSupport.numbered_name(0))
			screen.roster.delete_selected()
			_press(module, KEY_Z)
			return screen.roster.has_pending()
		QUIT_ROUTE:
			_press(module, KEY_ESCAPE)
		NOTICE_ROUTE:
			_press(module, KEY_Z)
		REMOVE_ROUTE, CLOSING_ROUTE:
			var event = EngineTestSupport.key_press(KEY_R)
			event.ctrl_pressed = true
			module.flow.handle_input(event)
	clock.step_ticks(BOX_TICKS)
	var box = module.flow.top_screen() as RrfQuestionBox
	if box == null:
		return false
	if route == CLOSING_ROUTE:
		_press(module, KEY_N)
		return box.is_answered
	return true

static func _press(module: RrfModule, keycode: Key) -> void:
	module.flow.handle_input(EngineTestSupport.key_press(keycode))
