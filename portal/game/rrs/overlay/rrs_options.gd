class_name RrsOptions
extends RrsScreen

const SIGN_IN_ROUTE = "sign_in"
const PICTURE = "picture"
const HELP = "help"
const CHANGE_PLAYER = "change_player"
const MUSIC = "music"
const QUIT = "quit"
const CLOSE = "close"
const SLIDES = "slides"
const PAGE_ACTIONS = ["first_page_or_close_help", "next_page", "previous_page", "second_chapter", "third_chapter", "fourth_chapter"]
const ANIMATION_ROW = 0
const BOARD_ROW = 1
const REST_EVENT = 1
const PRESSED_EVENT = 2
const MUSIC_TURNING_ON_EVENT = 5
const MUSIC_TURNING_OFF_EVENT = 2
const MILLISECONDS_PER_SECOND = 1000

var table: Dictionary = {}
var view: RrsComposition = null
var pages: RrsOptionsPages = null
var picture_show: RrsPictureShow = null
var greeting_key = ""
var pressed_action = ""
var locked = false
var has_left = false
var _control_rows: Dictionary = {}
var _press_milliseconds = 0
var _music_milliseconds = -1
var _animation_parts: Array = []
var _animation_part = 0
var _animation_events: Array = []
var _animation_milliseconds = 0
var _line_handle = TlcSoundPool.NO_HANDLE

func enter() -> void:
	freezes_screens_below = true
	table = words().table(RrsAssets.TABLE_OPTIONS)
	silence_sounds()
	_show_pad_below(false)
	pages = RrsOptionsPages.create(self, module.text_layout(str(table.text)))
	picture_show = RrsPictureShow.create(self)
	_build()
	var greetings: Array = table.greeting.sounds
	greeting_key = str(greetings[session().random.randi_range(0, greetings.size() - 1)])
	play_sound(greeting_key, TlcSoundChannel.Category.SPEECH)

func exit() -> void:
	_show_pad_below(true)
	picture_show.close()
	pages.close()

func set_frozen(frozen: bool) -> void:
	super(frozen)
	if not frozen and view != null:
		control_actor(MUSIC).show_event(_music_rest_event())

func _show_pad_below(shown: bool) -> void:
	var below = flow.base_screen() as RrsScreen
	if below != null:
		below.show_pad(shown)

func control_actor(action: String) -> TlcActor:
	return view.row_actor(_control_rows.get(action, -1))

func animation_actor() -> TlcActor:
	return view.row_actor(ANIMATION_ROW)

func board_actor() -> TlcActor:
	return view.row_actor(BOARD_ROW)

func on_advance(milliseconds: int) -> void:
	if has_left:
		return
	if locked:
		if not module.host.sound_pool.is_active(_line_handle):
			has_left = true
			module.replace_screen(SIGN_IN_ROUTE)
		return
	picture_show.advance(milliseconds)
	_advance_animation(milliseconds)
	_advance_music(milliseconds)
	_advance_press(milliseconds)

func zone_at(point: Vector2i) -> String:
	if picture_show.is_open():
		return ANYWHERE_ZONE
	var action = action_at(point)
	if action != "":
		return action
	if animation_actor().is_opaque_at(point):
		return "" if pages.is_open else "animation"
	return "" if board_actor().is_opaque_at(point) else ANYWHERE_ZONE

func on_pointer(event: InputEventMouse) -> bool:
	var button = event as InputEventMouseButton
	if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		click(Vector2i(button.position))
	return true

func click(point: Vector2i) -> void:
	if locked or has_left:
		return
	if picture_show.is_open():
		picture_show.next()
		return
	var action = action_at(point)
	var on_board = action != "" or board_actor().is_opaque_at(point) or animation_actor().is_opaque_at(point)
	if not on_board:
		close_board()
		return
	_stop_greeting()
	if pressed_action != "":
		return
	if action != "":
		_press(action)
	elif not pages.is_open and animation_actor().is_opaque_at(point):
		_play_animation()

func action_at(point: Vector2i) -> String:
	for action in _control_rows:
		var actor = control_actor(action)
		if actor.visible and PAGE_ACTIONS.has(action) == pages.is_open and actor.is_opaque_at(point):
			return action
	return ""

func can_toggle_options() -> bool:
	return not locked and not has_left

func on_key_event(event: InputEventKey) -> bool:
	if event.echo or locked or has_left:
		return true
	if event.keycode == KEY_ESCAPE:
		open_quit_question()
	elif event.keycode == KEY_M and event.ctrl_pressed:
		_toggle_music_control()
	elif event.keycode == KEY_P and event.ctrl_pressed:
		play_sound(str(table.action_sounds.close.sound))
		close_board()
	elif event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
		if picture_show.is_open():
			picture_show.next()
		else:
			close_board()
	elif event.keycode == KEY_SPACE and picture_show.is_open():
		picture_show.close()
	return true

func handle_back() -> void:
	if locked or has_left:
		return
	if picture_show.is_open():
		picture_show.close()
	elif pages.is_open:
		_close_pages()
	else:
		close_board()

func close_board() -> void:
	has_left = true
	module.close_overlay()

func _build() -> void:
	view = composition(str(table.composition))
	view.build(self)
	for entry in table.controls:
		for row_index in view.rows.size():
			if str(view.rows[row_index].key) == str(entry.sequence) and row_index != ANIMATION_ROW:
				_control_rows[str(entry.action)] = row_index
	for row_index in view.rows.size():
		view.row_actor(row_index).show_event(REST_EVENT)
	control_actor(MUSIC).show_event(_music_rest_event())
	_read_animation_parts()
	_apply_layers()

func _apply_layers() -> void:
	for row_index in view.rows.size():
		view.row_actor(row_index).layer = layer_base + RrsAssets.OPTIONS_CONTROL_LAYER + row_index
	for action in PAGE_ACTIONS:
		var actor = control_actor(action)
		var row_index: int = _control_rows[action]
		actor.layer = layer_base + (RrsAssets.OPTIONS_PAGE_LAYER if pages.is_open else RrsAssets.OPTIONS_CONTROL_LAYER - row_index)
		actor.visible = pages.is_open and pages.pages.controls().has(action)
	if pages.is_open:
		board_actor().layer = layer_base + RrsAssets.OPTIONS_PAGE_BOARD_LAYER

func _press(action: String) -> void:
	pressed_action = action
	_press_milliseconds = 0
	if action == MUSIC:
		_toggle_music_control()
		var sound = table.music_turned_on if session().music_enabled else table.music_turned_off
		play_sound(str(sound.sound), TlcSoundChannel.Category.SPEECH)
	else:
		control_actor(action).show_event(REST_EVENT)

func _advance_press(milliseconds: int) -> void:
	if pressed_action == "":
		return
	var before = _press_milliseconds
	_press_milliseconds += milliseconds
	var step = RrsAssets.OPTIONS_PRESS_MILLISECONDS
	if pressed_action != MUSIC and before < step and _press_milliseconds >= step:
		control_actor(pressed_action).show_event(PRESSED_EVENT)
	if _press_milliseconds < step * 2:
		return
	var action = pressed_action
	pressed_action = ""
	if action != MUSIC:
		control_actor(action).show_event(REST_EVENT)
		_run(action)

func _run(action: String) -> void:
	if table.action_sounds.has(action):
		_line_handle = play_sound(str(table.action_sounds[action].sound))
	match action:
		CHANGE_PLAYER:
			locked = true
		PICTURE:
			picture_show.open([table.picture])
		SLIDES:
			picture_show.open(table.slides.sequences, int(table.slides.ticks) * MILLISECONDS_PER_SECOND / RrsAssets.OPTIONS_SLIDE_TICKS_PER_SECOND)
		HELP:
			pages.open()
			_apply_layers()
		QUIT:
			open_quit_question()
		CLOSE:
			close_board()
		_:
			_turn_page(action)

func _turn_page(action: String) -> void:
	match action:
		RrsInformationPages.FIRST:
			if not pages.pages.first():
				_close_pages()
				return
		RrsInformationPages.NEXT:
			pages.pages.next()
		RrsInformationPages.PREVIOUS:
			pages.pages.previous()
		_:
			pages.pages.open_chapter(RrsInformationPages.CHAPTERS.find(action) + RrsInformationPages.FIRST_LISTED_CHAPTER)
	pages.show_page()
	_apply_layers()

func _close_pages() -> void:
	pressed_action = ""
	pages.close()
	_apply_layers()

func _stop_greeting() -> void:
	if greeting_key != "":
		stop_sound_key(greeting_key)
		greeting_key = ""

func _music_rest_event() -> int:
	return RrsAssets.OPTIONS_MUSIC_ON_EVENT if session().music_enabled else RrsAssets.OPTIONS_MUSIC_OFF_EVENT

func _toggle_music_control() -> void:
	module.toggle_music()
	_music_milliseconds = 0
	control_actor(MUSIC).show_event(MUSIC_TURNING_ON_EVENT if session().music_enabled else MUSIC_TURNING_OFF_EVENT)

func _advance_music(milliseconds: int) -> void:
	if _music_milliseconds < 0:
		return
	_music_milliseconds += milliseconds
	if _music_milliseconds >= RrsAssets.OPTIONS_PRESS_MILLISECONDS:
		_music_milliseconds = -1
		control_actor(MUSIC).show_event(_music_rest_event())

func _read_animation_parts() -> void:
	var part: Array = []
	var events = animation_actor().current_track()
	for ii in events.size():
		if events[ii].is_cel():
			part.append(ii)
		elif not part.is_empty():
			_animation_parts.append(part)
			part = []

func _play_animation() -> void:
	if not _animation_events.is_empty() or _animation_parts.is_empty():
		return
	_animation_events = _animation_parts[_animation_part].duplicate()
	_animation_part = (_animation_part + 1) % _animation_parts.size()
	_animation_milliseconds = 0
	animation_actor().show_event(_animation_events.pop_front())

func _advance_animation(milliseconds: int) -> void:
	if _animation_events.is_empty() and animation_actor().event_index == REST_EVENT:
		return
	_animation_milliseconds += milliseconds
	if _animation_milliseconds < RrsAssets.OPTIONS_PRESS_MILLISECONDS:
		return
	_animation_milliseconds = 0
	animation_actor().show_event(REST_EVENT if _animation_events.is_empty() else _animation_events.pop_front())
