class_name RrfHubScreen
extends RrfScreen

enum State { GREETING, WAITING, HINT, FAREWELL, OPENING_OPTIONS, OVERLAY, LEAVING }

const SCREEN_NAME = "hub"
const CLOCK_SCREEN = "progress_clock"
const OPTIONS_SCREEN = "options"
const QUIT_SCREEN = "yes_no"
const OPTIONS_SPOT = "options"
const MOUSE_TARGET = "mouse"
const DOOR_TIMER = "doors"
const OPTIONS_TIMER = "options_press"
const FIELD_MUSIC = "music"
const FIELD_RETURN_MUSIC = "return_music"
const FIELD_OUTBOUND_MUSIC = "outbound_music"
const PRESS_BUTTONS = [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]
const FIRST_PRINTABLE = 0x20

var state = State.WAITING
var arrival = ""
var is_first_greeting = false
var mouse_host: RrfHubHost = null
var doors: RrfHubDoors = null
var options_button: RrfOptionsButton = null
var ambient: RrfAmbient = null
var destination = ""
var loop_handle = TlcSoundPool.NO_HANDLE
var return_handle = TlcSoundPool.NO_HANDLE
var travel_handle = TlcSoundPool.NO_HANDLE
var _loop_wanted = false
var _kept_handle = TlcSoundPool.NO_HANDLE
var _mouse_hidden = false
var _pool: TlcSoundPool = null

func enter() -> void:
	show_scene(RrfAssets.HUB_PALETTE, RrfAssets.HUB_BACKGROUND)
	arrival = _arrival_from(module.previous_screen)
	ambient = RrfAmbient.create(self, RrfAssets.HUB_AMBIENT_SHEETS, RrfAssets.HUB_AMBIENT_LAYERS, func(): return not _first_visit_flag())
	create_still_actor(RrfAssets.HUB_STILL_PARTS_SHEET, RrfAssets.HUB_STILL_PARTS_LAYER, Vector2i.ZERO).show_frame(0, 0)
	create_still_actor(RrfAssets.HUB_STILL_PARTS_SHEET, RrfAssets.HUB_STILL_PARTS_LAYER, Vector2i.ZERO).show_frame(0, 1)
	doors = RrfHubDoors.create(self)
	options_button = RrfOptionsButton.create(self, RrfCharacterSheet.from_pack(stage.pack, RrfAssets.HUB_OPTIONS_BUTTON_SHEET), RrfAssets.HUB_OPTIONS_BUTTON_LAYER)
	for ii in range(RrfAssets.HUB_REGIONS.size() - 1, -1, -1):
		hotspots.add_rect(RrfAssets.HUB_REGIONS[ii].spot, RrfAssets.HUB_REGIONS[ii].rect)
	_pool = module.host.use_sound_pool()
	_pool.set_voice_count(RrfAssets.HUB_VOICE_COUNT)
	_pool.priority_interrupts = true
	mouse_host = RrfHubHost.create(self, _pool)
	_start_music()
	start_repeating(DOOR_TIMER, RrfAssets.HUB_DOOR_FRAME_MILLISECONDS, _step_doors)
	is_first_greeting = _first_visit_flag() and mouse_host.place_data(arrival).is_empty()
	state = State.GREETING
	mouse_host.greet(arrival, is_first_greeting)
	_hover_options()
	refresh_cursor()

func exit() -> void:
	mouse_host.queue.clear()
	_stop_sounds()

func on_tick() -> void:
	super()
	if state == State.LEAVING:
		return
	if _mouse_hidden:
		_leave()
		return
	_step_music()
	mouse_host.queue.tick()
	if mouse_host.queue.is_busy():
		return
	match state:
		State.GREETING, State.HINT:
			_finish_talk()
		State.FAREWELL:
			mouse_host.mouse.hide()
			_mouse_hidden = true
		State.WAITING:
			mouse_host.mouse.tick(module.random_pick)

func on_idle() -> void:
	if state == State.WAITING:
		_hint()

func cursor_at(point: Vector2i) -> int:
	if state != State.WAITING:
		return RrfAssets.CursorNumber.ARROW
	var region = _region(hotspots.spot_at(Vector2(point)))
	return region.get("cursor", RrfAssets.CursorNumber.ARROW)

func is_waiting() -> bool:
	return state == State.WAITING

func on_pointer(event: InputEventMouse) -> bool:
	super(event)
	_hover_options()
	var button = event as InputEventMouseButton
	if button != null and button.pressed and PRESS_BUTTONS.has(button.button_index):
		_click(str(_region(hotspots.spot_at(Vector2(pointer_position))).get("target", "")))
	return true

func can_toggle_options() -> bool:
	return super() and state in [State.WAITING, State.GREETING, State.HINT]

func on_key_event(event: InputEventKey) -> bool:
	restart_idle()
	if event.echo:
		return true
	if event.ctrl_pressed:
		if event.keycode == KEY_P:
			_click(OPTIONS_SCREEN)
	elif event.keycode == KEY_ESCAPE:
		handle_back()
	elif event.unicode >= FIRST_PRINTABLE or (event.keycode >= KEY_SPACE and event.keycode <= KEY_ASCIITILDE):
		_click("")
	return true

func handle_back() -> void:
	match state:
		State.GREETING, State.HINT:
			_finish_talk()
			_ask_to_quit()
		State.WAITING:
			_ask_to_quit()

func resumed_from_overlay() -> void:
	state = State.WAITING
	options_button.show_pose(RrfAssets.HubOptionsPose.REST)
	_hover_options()
	_start_loop()
	restart_idle()
	refresh_cursor()

func _click(target: String) -> void:
	match state:
		State.FAREWELL:
			_leave()
		State.GREETING:
			if is_first_greeting and target != OPTIONS_SCREEN:
				return
			_finish_talk()
			_act(target)
		State.HINT:
			_finish_talk()
			_act(target)
		State.WAITING:
			_act(target)

func _act(target: String) -> void:
	match target:
		"":
			return
		OPTIONS_SCREEN:
			_press_options()
		MOUSE_TARGET:
			_hint()
		_:
			_farewell(target)

func _hint() -> void:
	state = State.HINT
	mouse_host.hint()
	refresh_cursor()

func _finish_talk() -> void:
	mouse_host.settle()
	state = State.WAITING
	is_first_greeting = false
	session().clear_first_visit(SCREEN_NAME)
	refresh_cursor()

func _farewell(target: String) -> void:
	destination = target
	state = State.FAREWELL
	var data = mouse_host.place_data(target)
	if not data.is_empty():
		_loop_wanted = false
		_pool.stop(loop_handle)
		_pool.stop(return_handle)
		travel_handle = _play_music(data[FIELD_OUTBOUND_MUSIC], RrfAssets.HUB_MUSIC_PRIORITY)
	mouse_host.farewell(target)
	refresh_cursor()

func _leave() -> void:
	state = State.LEAVING
	mouse_host.queue.clear()
	var takes_a_trip = not mouse_host.place_data(destination).is_empty()
	_kept_handle = travel_handle if takes_a_trip else TlcSoundPool.NO_HANDLE
	_stop_sounds()
	if session().has_active():
		session().save()
	module.cursors.hide_cursor()
	if takes_a_trip:
		module.travel_to(destination, travel_handle)
	else:
		module.show_screen(destination)

func _stop_sounds() -> void:
	for handle in _pool.playing_handles():
		if handle != _kept_handle:
			_pool.stop(handle)

func _press_options() -> void:
	state = State.OPENING_OPTIONS
	options_button.show_pose(RrfAssets.HubOptionsPose.PRESSED)
	start_repeating(OPTIONS_TIMER, RrfAssets.HUB_OPTIONS_PRESS_MILLISECONDS, _open_options)
	refresh_cursor()

func _open_options() -> void:
	stop_repeating(OPTIONS_TIMER)
	options_button.hide()
	_open_overlay(OPTIONS_SCREEN)

func _ask_to_quit() -> void:
	_open_overlay(QUIT_SCREEN)

func _open_overlay(screen_name: String) -> void:
	state = State.OVERLAY
	_loop_wanted = false
	_pool.stop_all()
	refresh_cursor()
	module.show_screen(screen_name)

func _start_music() -> void:
	var carried = module.take_carried_music()
	var data = mouse_host.place_data(arrival)
	if data.is_empty():
		_start_loop()
		return
	_loop_wanted = true
	return_handle = carried if carried != TlcSoundPool.NO_HANDLE else _play_music(data[FIELD_RETURN_MUSIC], RrfAssets.HUB_MUSIC_PRIORITY)

func _step_music() -> void:
	if _loop_wanted and not _pool.is_active(return_handle):
		_start_loop()

func _start_loop() -> void:
	_loop_wanted = false
	loop_handle = _play_music(words().table(RrfAssets.TABLE_HUB_VOICES)[FIELD_MUSIC], RrfAssets.HUB_LOOP_PRIORITY, true)

func _play_music(key: String, priority: int, loops: bool = false) -> int:
	return _pool.play(key, TlcSoundChannel.Category.EFFECT, 0.0, loops, priority)

func _step_doors() -> void:
	var region = _region(hotspots.spot_at(Vector2(pointer_position)))
	doors.step(str(region.get("target", "")))

func _hover_options() -> void:
	if state == State.OPENING_OPTIONS or state == State.OVERLAY:
		return
	options_button.hover(hotspots.spot_at(Vector2(pointer_position)) == OPTIONS_SPOT)

func _first_visit_flag() -> bool:
	return session().has_active() and session().is_first_visit(SCREEN_NAME)

static func _arrival_from(screen_name: String) -> String:
	for place in RrfAssets.HUB_PLACE_SCREENS:
		if RrfAssets.HUB_PLACE_SCREENS[place].has(screen_name):
			return place
	return CLOCK_SCREEN if screen_name == CLOCK_SCREEN else RrfHubHost.SIGN_IN_ARRIVAL

static func _region(spot_name: String) -> Dictionary:
	for region in RrfAssets.HUB_REGIONS:
		if region.spot == spot_name:
			return region
	return {}
