extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const WAITING_ROUTE = "email_waiting"
const HELD_ROUTE = "email_piece_in_hand"
const FLIGHT_ROUTE = "email_mid_flight"
const WRONG_ROUTE = "email_wrong_tile"
const LEAVING_ROUTE = "email_leaving"
const INTRODUCTION_ROUTE = "email_mid_introduction"
const HELPER_LEAVING_ROUTE = "email_helper_leaving"
const SENDING_ROUTE = "email_send_sound"
const VERDICT_ROUTE = "email_verdict"
const PREVIEW_ROUTE = "email_print_preview"
const OPTIONS_ROUTE = "email_options"
const QUIT_ROUTE = "email_quit_question"
const ROUTES = [WAITING_ROUTE, HELD_ROUTE, FLIGHT_ROUTE, WRONG_ROUTE, LEAVING_ROUTE, INTRODUCTION_ROUTE, HELPER_LEAVING_ROUTE, SENDING_ROUTE, VERDICT_ROUTE, PREVIEW_ROUTE, OPTIONS_ROUTE, QUIT_ROUTE]
const TALK_ROUTES = [INTRODUCTION_ROUTE, HELPER_LEAVING_ROUTE]
const OVERLAY_KEYS = {PREVIEW_ROUTE: KEY_T, OPTIONS_ROUTE: KEY_P, QUIT_ROUTE: KEY_ESCAPE}
const STEP_LIMIT = 600
const PLAYER = "Exit Route"
const ROOM = 3
const BESIDE_LETTER = Vector2i(432, 100)
const STEP_MILLISECONDS = 25
const FLIGHT_STEPS = 21

static func reach(module: RrsModule, clock: TlcClock, route: String) -> bool:
	var session = module.session
	for player_name in session.profile_names():
		session.delete_profile(player_name)
	session.add_player(PLAYER)
	session.world_opened()
	session.record().activity = ROOM
	module.replace_screen(RrsModule.EMAIL_SCREEN)
	clock.step_ticks(2)
	var screen = module.flow.base_screen() as RrsEmailScreen
	if screen == null:
		return false
	if route == WAITING_ROUTE:
		return screen.state == RrsEmailScreen.State.WORKING
	if route == LEAVING_ROUTE:
		module.flow.handle_input(_control_key(KEY_D))
		return screen.state == RrsEmailScreen.State.LEAVING
	if route in TALK_ROUTES:
		return _reach_talk(module, clock, screen, route)
	if route == SENDING_ROUTE or route == VERDICT_ROUTE:
		return _reach_send(module, clock, screen, route)
	if OVERLAY_KEYS.has(route):
		return _reach_overlay(module, clock, route)
	var tray = screen.board.tray_rect(RrsEmailLetter.LEFT).get_center()
	module.flow.handle_input(EngineTestSupport.mouse_press(Vector2(tray)))
	if route == HELD_ROUTE:
		return screen.piece.is_held()
	var target = BESIDE_LETTER
	if route == WRONG_ROUTE:
		var blank = 0
		while screen.letter.side_of(blank) == RrsEmailLetter.LEFT:
			blank += 1
		target = screen.board.blank_corner(blank) + RrsEmailBoard.AIM_OFFSET
	module.flow.handle_input(EngineTestSupport.mouse_press(Vector2(target)))
	if route == WRONG_ROUTE:
		return screen.piece.state == RrsEmailPiece.State.COVERING
	for ii in FLIGHT_STEPS:
		clock.advanced.emit(STEP_MILLISECONDS)
	return screen.piece.state == RrsEmailPiece.State.FLYING

static func _reach_talk(module: RrsModule, clock: TlcClock, screen: RrsEmailScreen, route: String) -> bool:
	for ii in STEP_LIMIT:
		if screen.talker.line_queue.current_key != "":
			break
		clock.advanced.emit(STEP_MILLISECONDS)
	if route == INTRODUCTION_ROUTE:
		return screen.talker.figure.is_present() and screen.talker.line_queue.current_key != ""
	module.flow.handle_input(EngineTestSupport.key_press(KEY_A))
	return screen.talker.figure.is_busy() and not screen.talker.is_listing()

static func _reach_send(module: RrsModule, clock: TlcClock, screen: RrsEmailScreen, route: String) -> bool:
	for ii in RrsEmailLetter.BLANK_COUNT:
		screen.letter.place(ii, screen.letter.side_of(ii), screen.letter.event_of(screen.letter.side_of(ii)))
		screen.board.refresh_blank(ii)
	module.flow.handle_input(_control_key(KEY_S))
	if route == SENDING_ROUTE:
		return screen.send_handle != TlcSoundPool.NO_HANDLE
	module.flow.handle_input(EngineTestSupport.key_press(KEY_A))
	for ii in STEP_LIMIT:
		if screen.talker.figure.is_present():
			break
		clock.advanced.emit(STEP_MILLISECONDS)
	return screen.letter.was_sent and screen.talker.figure.is_present()

static func _reach_overlay(module: RrsModule, clock: TlcClock, route: String) -> bool:
	var keycode: Key = OVERLAY_KEYS[route]
	module.flow.handle_input(EngineTestSupport.key_press(keycode) if route == QUIT_ROUTE else _control_key(keycode))
	for ii in FLIGHT_STEPS:
		clock.advanced.emit(STEP_MILLISECONDS)
	clock.step_ticks(2)
	return not module.flow.overlays().is_empty()

static func _control_key(keycode: Key) -> InputEventKey:
	var event = EngineTestSupport.key_press(keycode)
	event.ctrl_pressed = true
	return event
