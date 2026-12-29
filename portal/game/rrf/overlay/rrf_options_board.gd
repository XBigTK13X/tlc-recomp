class_name RrfOptionsBoard
extends RrfScreen

enum State { OPEN, PRESSING, RETURNING, ASKING, CLOSING }

const PICTURE_CHOICE = "picture"
const BOOKS_CHOICE = "books"
const RETURN_CHOICE = "return"
const SLIDES_CHOICE = "slides"
const QUIT_CHOICE = "quit"
const SIGN_IN_CHOICE = "sign_in"
const QUIT_SCREEN = "yes_no"
const PRESS_TIMER = "press"
const SLIDE_TIMER = "slide"
const PRESS_BUTTONS = [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]
const FIRST_PRINTABLE = 0x20

var state = State.OPEN
var pages: RrfOptionsPages = null
var board: TlcActor = null
var corner: TlcActor = null
var voice_handle = TlcSoundPool.NO_HANDLE
var click_handle = TlcSoundPool.NO_HANDLE
var _corner_milliseconds = 0
var _return_milliseconds = 0
var _former_cursor = ""
var _table: Dictionary = {}
var _pool: TlcSoundPool = null

func enter() -> void:
	freezes_screens_below = true
	_table = words().table(RrfAssets.TABLE_OPTIONS)
	_former_cursor = module.cursors.current_name
	set_cursor(RrfAssets.CursorNumber.ARROW)
	_pool = module.host.use_sound_pool()
	_pool.priority_interrupts = true
	_pool.stop_all()
	stop_sound()
	board = create_still_actor(RrfAssets.OPTIONS_BOARD_SHEET, RrfAssets.OPTIONS_BOARD_LAYER, Vector2i.ZERO)
	board.show_frame(0, 0)
	corner = create_placed_actor(RrfAssets.OPTIONS_CORNER_SHEET, RrfAssets.OPTIONS_CORNER_LAYER, Vector2i.ZERO)
	corner.show_frame(0, 0)
	corner.visible = false
	pages = RrfOptionsPages.create(self, _table)
	pages.show_menu()
	_click_sound()

func exit() -> void:
	_pool.stop_all()
	if _former_cursor != "":
		module.cursors.set_cursor(_former_cursor)

func on_tick() -> void:
	if state == State.RETURNING:
		_return_milliseconds += TICK_MILLISECONDS
		if not _pool.is_active(voice_handle) or _return_milliseconds >= RrfAssets.OPTIONS_CLOSE_MILLISECONDS:
			_finish(RrfOptionsRules.Result.RETURN)
			return
	super()
	_step_corner()

func inert_spots() -> Array:
	return [RrfOptionsPages.PAPER_SPOT]

func on_pointer(event: InputEventMouse) -> bool:
	pointer_position = Vector2i(event.position)
	refresh_cursor()
	var button = event as InputEventMouseButton
	if button == null or not button.pressed or not PRESS_BUTTONS.has(button.button_index):
		return true
	if state == State.RETURNING:
		_finish(RrfOptionsRules.Result.RETURN)
		return true
	if state != State.OPEN:
		return true
	var spot = hotspots.spot_at(Vector2(pointer_position))
	if spot == "" or spot == RrfOptionsPages.PAPER_SPOT:
		return true
	_stop_voice()
	if spot == RrfOptionsPages.CORNER_SPOT or spot == RrfOptionsPages.REST_SPOT:
		_finish(RrfOptionsRules.Result.STAY)
	else:
		_press(spot)
	return true

func can_toggle_options() -> bool:
	return state == State.OPEN or state == State.RETURNING

func on_key_event(event: InputEventKey) -> bool:
	if event.echo:
		return true
	var is_chord = event.ctrl_pressed and event.keycode == KEY_P
	if state == State.RETURNING:
		var printable = event.unicode >= FIRST_PRINTABLE or (event.keycode >= KEY_SPACE and event.keycode <= KEY_ASCIITILDE)
		if is_chord or (printable and not event.ctrl_pressed) or event.keycode == KEY_ESCAPE:
			_finish(RrfOptionsRules.Result.RETURN)
	elif state != State.OPEN:
		return true
	elif is_chord:
		_stop_voice()
		_finish(RrfOptionsRules.Result.STAY)
	elif event.keycode == KEY_ESCAPE:
		handle_back()
	return true

func handle_back() -> void:
	if state == State.RETURNING:
		_finish(RrfOptionsRules.Result.RETURN)
		return
	if state != State.OPEN:
		return
	_stop_voice()
	match pages.page:
		RrfOptionsRules.Page.MENU:
			_finish(RrfOptionsRules.Result.STAY)
		RrfOptionsRules.Page.PICTURE:
			_press(RrfOptionsPages.BACK_SPOT)
		RrfOptionsRules.Page.SLIDES:
			_show_menu()
		_:
			_press(RrfOptionsPages.CLOSE_SPOT)

func resumed_from_overlay() -> void:
	state = State.OPEN
	refresh_cursor()

func _press(spot: String) -> void:
	state = State.PRESSING
	if spot == RETURN_CHOICE:
		_say(str(_table.return_sound))
	pages.buttons.press(spot)
	_click_sound()
	start_repeating(PRESS_TIMER, RrfAssets.OPTIONS_PRESS_MILLISECONDS, _release)

func _release() -> void:
	stop_repeating(PRESS_TIMER)
	var spot = pages.buttons.pressed_name
	pages.buttons.release()
	state = State.OPEN
	_act(spot)

func _act(spot: String) -> void:
	match spot:
		PICTURE_CHOICE:
			pages.show_picture()
			_say(str(_table.picture.sound))
		BOOKS_CHOICE:
			pages.show_books()
			_say(str(_table.books.sound))
		SLIDES_CHOICE:
			pages.show_slides()
			_say(str(_table.slides.sound), true)
			start_repeating(SLIDE_TIMER, int(_table.slides.slide_ms), _step_slides)
		RETURN_CHOICE:
			_return_milliseconds = 0
			state = State.RETURNING
		QUIT_CHOICE:
			state = State.ASKING
			module.show_screen(QUIT_SCREEN)
		SIGN_IN_CHOICE:
			_finish(RrfOptionsRules.Result.SIGN_IN)
		RrfOptionsPages.BACK_SPOT:
			_show_menu()
		RrfOptionsPages.CLOSE_SPOT:
			if pages.page == RrfOptionsRules.Page.BOOK:
				pages.show_books()
			else:
				_show_menu()
		RrfOptionsPages.PREVIOUS_SPOT:
			pages.turn(-1)
		RrfOptionsPages.NEXT_SPOT:
			pages.turn(1)
		_:
			pages.show_book(int(spot.trim_prefix(RrfOptionsPages.BOOK_SPOT)))

func _show_menu() -> void:
	stop_repeating(SLIDE_TIMER)
	pages.show_menu()

func _step_slides() -> void:
	if not pages.advance_slide():
		_stop_voice()
		_show_menu()

func _step_corner() -> void:
	_corner_milliseconds += TICK_MILLISECONDS
	var limit = RrfAssets.OPTIONS_CORNER_SHOWN_MILLISECONDS if corner.visible else RrfAssets.OPTIONS_CORNER_HIDDEN_MILLISECONDS
	if _corner_milliseconds >= limit:
		_corner_milliseconds = 0
		corner.visible = not corner.visible

func _click_sound() -> void:
	click_handle = _pool.play(str(_table.click_sound), TlcSoundChannel.Category.EFFECT, 0.0, false, RrfAssets.OPTIONS_CLICK_PRIORITY)

func _say(key: String, loops: bool = false) -> void:
	voice_handle = _pool.play(key, TlcSoundChannel.Category.SPEECH, 0.0, loops, RrfAssets.OPTIONS_VOICE_PRIORITY)

func _stop_voice() -> void:
	_pool.stop(voice_handle)

func _finish(result: RrfOptionsRules.Result) -> void:
	state = State.CLOSING
	var screen_name = module.current_screen
	var route = RrfOptionsRules.route_for(result, screen_name)
	if route == "":
		module.close_overlay_and_resume()
		return
	var left_screen = flow.base_screen() as RrfScreen
	left_screen.finish_leaving(false)
	if left_screen.plays_hour_on_leaving() and route != RrfOptionsRules.LEAVE_ROUTE:
		module.play_hour_movie(_go_to.bind(route, screen_name))
		return
	_go_to(route, screen_name)

func _go_to(route: String, screen_name: String) -> void:
	var place = module.place_of(screen_name)
	if route == RrfOptionsRules.HUB_SCREEN and place != "":
		module.travel_home(place, screen_name == RrfAssets.PLACE_OUTSIDE_SCREENS[place])
		return
	if route == RrfOptionsRules.SIGN_IN_SCREEN and session().has_active():
		session().save()
	module.show_screen(route)
