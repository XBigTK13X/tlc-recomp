class_name RrfInsideScreen
extends RrfScreen

enum State { GREETING, WAITING, TALKING, ENTERING, FAREWELL, OVERLAY, LEAVING }

const OPTIONS_SCREEN = "options"
const QUIT_SCREEN = "yes_no"
const EXIT_TARGET = "exit"
const FIELD_MUSIC = "music"
const FIELD_TARGET = "target"
const PRESS_BUTTONS = [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]
const FIRST_PRINTABLE = 0x20

var place_config: RrfInsidePlace = null
var state = State.GREETING
var greeting = RrfInsideTalk.Greeting.ARRIVAL
var is_first_greeting = false
var talk: RrfInsideTalk = null
var ambient: RrfAmbient = null
var destination = ""
var music_handle = TlcSoundPool.NO_HANDLE
var _state_before_overlay = State.WAITING
var _rabbit_gone = false
var _pool: TlcSoundPool = null

func enter() -> void:
	show_scene(place_config.palette, place_config.background)
	var from_outside = not place_config.activities.has(module.previous_screen)
	is_first_greeting = from_outside and _first_visit_flag()
	greeting = RrfInsideTalk.Greeting.RETURN
	if from_outside:
		greeting = RrfInsideTalk.Greeting.FIRST_VISIT if is_first_greeting else RrfInsideTalk.Greeting.ARRIVAL
	ambient = RrfAmbient.create_entries(self, place_config.ambient_entries, _ambient_enabled)
	for ii in range(place_config.regions.size() - 1, -1, -1):
		hotspots.add_rect(place_config.regions[ii].spot, place_config.regions[ii].rect)
	_pool = module.host.use_sound_pool()
	_pool.stop(module.take_carried_music())
	_pool.set_voice_count(RrfAssets.HUB_VOICE_COUNT)
	_pool.priority_interrupts = true
	talk = RrfInsideTalk.create(self, place_config, _pool)
	talk.pose_for_arrival(from_outside, is_first_greeting)
	_start_music()
	talk.greet(greeting, _everything_done())
	refresh_cursor()

func exit() -> void:
	talk.clear()
	_pool.stop_all()

func on_tick() -> void:
	if state == State.OVERLAY or state == State.LEAVING:
		return
	super()
	if _rabbit_gone:
		_leave()
		return
	talk.tick()
	if talk.is_speaking():
		return
	match state:
		State.GREETING, State.TALKING:
			_end_speech(false)
		State.ENTERING:
			_leave()
		State.FAREWELL:
			talk.hide_rabbit()
			_rabbit_gone = true

func on_idle() -> void:
	if state != State.WAITING:
		return
	state = State.TALKING
	talk.idle_hint()
	refresh_cursor()

func cursor_at(point: Vector2i) -> int:
	if state != State.WAITING:
		return RrfAssets.CursorNumber.ARROW
	return _region(hotspots.spot_at(Vector2(point))).get("cursor", RrfAssets.CursorNumber.ARROW)

func is_waiting() -> bool:
	return state == State.WAITING

func on_pointer(event: InputEventMouse) -> bool:
	super(event)
	var button = event as InputEventMouseButton
	if button != null and button.pressed and PRESS_BUTTONS.has(button.button_index):
		_click(str(_region(hotspots.spot_at(Vector2(pointer_position))).get(FIELD_TARGET, "")))
	return true

func can_toggle_options() -> bool:
	return super() and (state == State.WAITING or state == State.TALKING or (state == State.GREETING and not is_first_greeting))

func on_key_event(event: InputEventKey) -> bool:
	restart_idle()
	if event.echo:
		return true
	if event.ctrl_pressed:
		if event.keycode == KEY_P:
			_open_board()
	elif event.keycode == KEY_ESCAPE:
		handle_back()
	elif event.unicode >= FIRST_PRINTABLE or (event.keycode >= KEY_SPACE and event.keycode <= KEY_ASCIITILDE):
		_click("")
	return true

func handle_back() -> void:
	match state:
		State.GREETING:
			if is_first_greeting:
				_open_overlay(QUIT_SCREEN)
				return
			_end_speech(true)
			_farewell()
		State.TALKING:
			_end_speech(true)
			_farewell()
		State.WAITING:
			_farewell()
		State.ENTERING, State.FAREWELL:
			_leave()

func resumed_from_overlay() -> void:
	if state != State.OVERLAY:
		return
	state = _state_before_overlay
	if state == State.GREETING:
		talk.drop_current()
	_start_music()
	restart_idle()
	refresh_cursor()

func finish_leaving(_quitting: bool) -> void:
	if session().has_active():
		session().save()

func _click(target: String) -> void:
	match state:
		State.ENTERING, State.FAREWELL:
			_leave()
		State.GREETING:
			if is_first_greeting:
				return
			_end_speech(true)
			_act(target)
		State.TALKING:
			_end_speech(true)
			_act(target)
		State.WAITING:
			_act(target)

func _act(target: String) -> void:
	if target == "":
		return
	if target == EXIT_TARGET:
		_farewell()
	elif place_config.activities.has(target):
		_enter_activity(target)
	else:
		state = State.TALKING
		talk.hint(target)
		refresh_cursor()

func _enter_activity(activity: String) -> void:
	destination = activity
	var speech = talk.entry_lines(activity)
	if speech.is_empty():
		_leave()
		return
	state = State.ENTERING
	talk.say(speech)
	refresh_cursor()

func _farewell() -> void:
	destination = EXIT_TARGET
	state = State.FAREWELL
	talk.farewell()
	refresh_cursor()

func _end_speech(was_cut: bool) -> void:
	talk.settle(was_cut)
	var was_greeting = state == State.GREETING
	state = State.WAITING
	if was_greeting:
		is_first_greeting = false
		session().clear_first_visit(place_config.place)
		ambient.restart_timer()
		if place_config.restarts_idle_after_greeting:
			restart_idle()
	refresh_cursor()

func _leave() -> void:
	state = State.LEAVING
	talk.clear()
	_pool.stop_all()
	finish_leaving(false)
	module.cursors.hide_cursor()
	if destination == EXIT_TARGET:
		module.travel_home(place_config.place, false)
	else:
		module.show_screen(destination)

func _open_board() -> void:
	match state:
		State.ENTERING, State.FAREWELL:
			_leave()
		State.GREETING:
			if is_first_greeting:
				return
			_end_speech(true)
			_open_overlay(OPTIONS_SCREEN)
		State.TALKING:
			_end_speech(true)
			_open_overlay(OPTIONS_SCREEN)
		State.WAITING:
			_open_overlay(OPTIONS_SCREEN)

func _open_overlay(screen_name: String) -> void:
	_state_before_overlay = state
	state = State.OVERLAY
	_pool.stop_all()
	refresh_cursor()
	module.show_screen(screen_name)

func _start_music() -> void:
	music_handle = _pool.play(str(talk.table()[FIELD_MUSIC]), TlcSoundChannel.Category.EFFECT, 0.0, true, RrfAssets.HUB_LOOP_PRIORITY)

func _ambient_enabled() -> bool:
	return not is_first_greeting

func _everything_done() -> bool:
	return place_config.activities.all(func(activity): return session().is_complete(activity))

func _first_visit_flag() -> bool:
	return session().has_active() and session().is_first_visit(place_config.place)

func _region(spot_name: String) -> Dictionary:
	for region in place_config.regions:
		if region.spot == spot_name:
			return region
	return {}
