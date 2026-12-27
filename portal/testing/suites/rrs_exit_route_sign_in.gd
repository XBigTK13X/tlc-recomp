extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const EMPTY_ROUTE = "sign_in_empty"
const CHOSEN_ROUTE = "sign_in_chosen"
const PENDING_ROUTE = "sign_in_pending"
const INSTRUCTION_ROUTE = "sign_in_instruction"
const NEW_WELCOME_ROUTE = "sign_in_welcome_new"
const BACK_WELCOME_ROUTE = "sign_in_welcome_back"
const REMOVE_ROUTE = "sign_in_remove"
const FULL_ROUTE = "sign_in_full"
const QUIT_ROUTE = "sign_in_quit_question"
const HELD_ROUTE = "sign_in_row_held"
const ROUTES = [EMPTY_ROUTE, CHOSEN_ROUTE, PENDING_ROUTE, INSTRUCTION_ROUTE, NEW_WELCOME_ROUTE, BACK_WELCOME_ROUTE, REMOVE_ROUTE, FULL_ROUTE, QUIT_ROUTE, HELD_ROUTE]
const PLAYER = "Exit Route"
const ROW_SCAN_STEP = 8

static func reach(module: RrsModule, clock: TlcClock, route: String) -> bool:
	var session = module.session
	for player_name in session.profile_names():
		session.delete_profile(player_name)
	if route != EMPTY_ROUTE and route != NEW_WELCOME_ROUTE:
		session.create_profile(PLAYER)
		session.set_active_profile(PLAYER)
	module.replace_screen("sign_in")
	clock.step_ticks(2)
	var screen = module.flow.base_screen() as RrsSignInScreen
	if screen == null:
		return false
	match route:
		EMPTY_ROUTE:
			return screen.roster.is_lone_blank()
		HELD_ROUTE:
			return _hold_row(module, screen)
		CHOSEN_ROUTE:
			return screen.roster.selected_name() == PLAYER
		INSTRUCTION_ROUTE:
			return module.host.sound_pool.is_active(screen.instruction_handle)
		PENDING_ROUTE:
			_key(module, KEY_Z)
			return screen.roster.has_pending()
		NEW_WELCOME_ROUTE:
			_key(module, KEY_Z)
			_key(module, KEY_ENTER)
			return screen.locked and screen.curtain == null
		BACK_WELCOME_ROUTE:
			session.record().activity = RrsProgress.RETURNING_ACTIVITY
			_key(module, KEY_ENTER)
			return screen.locked and screen.curtain != null
		REMOVE_ROUTE:
			screen.ask_to_remove()
		FULL_ROUTE:
			module.show_screen("sign_in_full")
		QUIT_ROUTE:
			screen.ask_to_quit()
	clock.step_ticks(2)
	return not module.flow.overlays().is_empty()

static func _hold_row(module: RrsModule, screen: RrsSignInScreen) -> bool:
	for height in RrsAssets.NATIVE_SIZE.y:
		for width in range(0, RrsAssets.NATIVE_SIZE.x, ROW_SCAN_STEP):
			if screen.row_at(Vector2i(width, height)) != RrsSignInScreen.NO_ROW:
				var touch = EngineTestSupport.mouse_press(Vector2(width, height))
				touch.device = InputEvent.DEVICE_ID_EMULATION
				module.flow.handle_input(touch)
				return screen._held_row != RrsSignInScreen.NO_ROW
	return false

static func _key(module: RrsModule, keycode: Key) -> void:
	var event = EngineTestSupport.key_press(keycode)
	event.unicode = keycode if keycode == KEY_Z else 0
	module.flow.handle_input(event)
