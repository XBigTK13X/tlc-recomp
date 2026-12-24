extends RefCounted

const ENTRY_ROUTE = "clock_entry_voice"
const WAITING_ROUTE = "clock_waiting"
const CLICK_ROUTE = "clock_click_voice"
const PICTURE_ROUTE = "clock_picture"
const BOARD_ROUTE = "clock_under_board"
const ROUTES = [ENTRY_ROUTE, WAITING_ROUTE, CLICK_ROUTE, PICTURE_ROUTE, BOARD_ROUTE]
const PROFILE_NAME = "Amy"

static func prepare(module: RrfModule) -> bool:
	module.session.delete_profile(PROFILE_NAME)
	if not module.session.create_profile(PROFILE_NAME) or not module.session.sign_in(PROFILE_NAME):
		return false
	module.session.clear_first_visit("hub")
	return true

static func reach(module: RrfModule, clock: TlcClock, route: String) -> bool:
	clock.step_ticks(1)
	var screen = module.flow.base_screen() as RrfProgressClockScreen
	if screen == null:
		return false
	if route == ENTRY_ROUTE:
		return screen.state == RrfProgressClockScreen.State.ENTRY_VOICE
	screen.on_key_event(_key(KEY_A))
	if route == WAITING_ROUTE:
		return screen.state == RrfProgressClockScreen.State.WAITING
	if route == BOARD_ROUTE:
		var chord = _key(KEY_P)
		chord.ctrl_pressed = true
		module.flow.handle_input(chord)
		clock.step_ticks(1)
		return module.flow.top_screen() is RrfOptionsBoard
	var spot = RrfProgressClockScreen.SPEAKER_SPOT if route == CLICK_ROUTE else RrfProgressClockScreen.PICTURE_SPOT
	var press = InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = Vector2(screen.hotspots.spot_rect(spot).get_center())
	module.flow.handle_input(press)
	clock.step_ticks(1)
	if route == CLICK_ROUTE:
		return screen.state == RrfProgressClockScreen.State.CLICK_VOICE
	return module.flow.top_screen() is RrfProgressPicture

static func _key(keycode: Key) -> InputEventKey:
	var event = InputEventKey.new()
	event.keycode = keycode
	event.pressed = true
	return event
