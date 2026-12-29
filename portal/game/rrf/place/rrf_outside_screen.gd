class_name RrfOutsideScreen
extends RrfScreen

enum State { GREETING, WAITING, ANSWERING, TALKING, SOLVING, FAREWELL, OVERLAY, LEAVING, LOCKED }

const OPTIONS_SCREEN = "options"
const EXIT_TARGET = "exit"
const GAME_TARGET = "game"
const FIELD_TARGET = "target"
const PRESS_BUTTONS = [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]
const FIRST_PRINTABLE = 0x20

var place_config: RrfOutsidePlace = null
var state = State.GREETING
var is_first_greeting = false
var answer_solves = false
var talk: RrfOutsideTalk = null
var game: RrfOutsideGame = null
var loop_sound = ""
var loop_handle = TlcSoundPool.NO_HANDLE
var sounds: TlcSoundPool = null
var _state_before_overlay = State.WAITING
var _rabbit_gone = false
var _goes_inside = false
var _song_due = false

func enter() -> void:
	show_scene(place_config.palette, place_config.background)
	for ii in range(place_config.regions.size() - 1, -1, -1):
		hotspots.add_rect(place_config.regions[ii].spot, place_config.regions[ii].rect)
	sounds = module.host.use_sound_pool()
	sounds.stop(module.take_carried_music())
	sounds.set_voice_count(RrfAssets.HUB_VOICE_COUNT)
	sounds.priority_interrupts = true
	talk = RrfOutsideTalk.create(self, place_config, sounds)
	game = place_config.game_class.new()
	game.screen = self
	game.build()
	is_first_greeting = session().has_active() and session().is_first_visit(place_config.screen_name)
	loop_sound = place_config.pick_loop_sound(self)
	_start_loop()
	talk.greet(is_first_greeting)
	refresh_cursor()

func exit() -> void:
	game.release()
	game.screen = null
	talk.clear()
	sounds.stop_all()

func on_tick() -> void:
	if state == State.OVERLAY or state == State.LEAVING:
		return
	super()
	if _rabbit_gone:
		_leave()
		return
	talk.tick()
	game.on_tick()
	if talk.is_speaking():
		return
	match state:
		State.GREETING, State.TALKING, State.ANSWERING:
			_end_speech()
		State.SOLVING:
			_finish_with(true)
		State.FAREWELL:
			_finish_with(false)

func on_idle() -> void:
	if state == State.WAITING:
		say(game.idle_lines())

func cursor_at(point: Vector2i) -> int:
	if state != State.WAITING:
		return RrfAssets.CursorNumber.ARROW
	var spot = hotspots.spot_at(Vector2(point))
	var region = _region(spot)
	if region.get(FIELD_TARGET, "") == GAME_TARGET:
		return game.cursor_for(spot, point)
	return region.get("cursor", RrfAssets.CursorNumber.ARROW)

func is_waiting() -> bool:
	return state == State.WAITING

func on_pointer(event: InputEventMouse) -> bool:
	super(event)
	var button = event as InputEventMouseButton
	if button != null and button.pressed and PRESS_BUTTONS.has(button.button_index):
		_press(hotspots.spot_at(Vector2(pointer_position)))
	return true

func can_toggle_options() -> bool:
	return super() and (state in [State.WAITING, State.TALKING, State.ANSWERING] or (state == State.GREETING and not is_first_greeting))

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
		_press("")
	return true

func handle_back() -> void:
	match state:
		State.OVERLAY, State.LEAVING, State.LOCKED:
			pass
		State.GREETING when is_first_greeting and not place_config.exit_works_when_locked:
			module.ask_to_leave()
		_:
			_press_exit()

func resumed_from_overlay() -> void:
	match state:
		State.OVERLAY:
			state = _state_before_overlay
		State.GREETING:
			if is_first_greeting:
				talk.drop_current()
			else:
				_end_speech()
		State.TALKING, State.ANSWERING:
			_end_speech()
		State.SOLVING:
			go_inside()
			return
		State.LEAVING:
			return
	_start_loop()
	restart_idle()
	refresh_cursor()

func finish_leaving(_quitting: bool) -> void:
	if session().has_active():
		session().save()

func say(speech: Array) -> void:
	state = State.TALKING
	talk.say(speech)
	refresh_cursor()

func say_answer(speech: Array, solves: bool) -> void:
	answer_solves = solves
	state = State.ANSWERING
	talk.say(speech)
	refresh_cursor()

func start_solving(queue_filler: Callable) -> void:
	state = State.SOLVING
	_goes_inside = true
	talk.clear()
	queue_filler.call(talk.queue)
	talk.queue.start_next()
	refresh_cursor()

func lock_input() -> void:
	state = State.LOCKED
	refresh_cursor()

func unlock_input() -> void:
	state = State.WAITING
	refresh_cursor()

func go_inside() -> void:
	_goes_inside = true
	_leave()

func _only_cuts() -> bool:
	match state:
		State.GREETING:
			return not is_first_greeting and not place_config.press_acts_after_greeting
		State.TALKING:
			return _song_due
		State.ANSWERING:
			return answer_solves and not game.solving_can_be_cut()
	return false

func _press(spot: String) -> void:
	if _only_cuts():
		_end_speech()
		return
	var target = str(_region(spot).get(FIELD_TARGET, ""))
	if target == EXIT_TARGET:
		if state != State.GREETING or not is_first_greeting or place_config.exit_works_when_locked:
			_press_exit()
		return
	match state:
		State.SOLVING:
			if game.solving_can_be_cut():
				go_inside()
		State.FAREWELL:
			_leave()
		State.GREETING:
			if is_first_greeting:
				return
			_end_speech()
			if place_config.press_acts_after_greeting:
				_act(spot, target)
		State.TALKING:
			_end_speech()
			_act(spot, target)
		State.ANSWERING:
			var solves = answer_solves
			_end_speech()
			if not solves:
				_act(spot, target)
			elif game.solving_can_be_cut():
				go_inside()
		State.WAITING:
			_act(spot, target)

func _act(spot: String, target: String) -> void:
	if target == GAME_TARGET:
		game.on_press(spot, pointer_position)
	elif talk.has_speaker(target):
		say(talk.hint_lines(target) if talk.has_hint(target) else game.idle_lines())

func _press_exit() -> void:
	if _only_cuts():
		_end_speech()
		return
	match state:
		State.LOCKED:
			return
		State.SOLVING:
			if game.solving_can_be_cut():
				go_inside()
			return
		State.FAREWELL:
			_leave()
			return
		State.ANSWERING when not answer_solves:
			_end_speech()
	_goes_inside = false
	if not place_config.has_farewell:
		_leave()
		return
	talk.rest()
	state = State.FAREWELL
	talk.farewell()
	refresh_cursor()

func _finish_with(goes_inside: bool) -> void:
	_goes_inside = goes_inside
	if not goes_inside or place_config.hides_rabbit_before_inside:
		talk.hide_rabbit()
		_rabbit_gone = true
	else:
		_leave()

func _end_speech() -> void:
	var former = state
	talk.rest()
	state = State.WAITING
	if former == State.GREETING:
		var was_first = is_first_greeting
		is_first_greeting = false
		session().clear_first_visit(place_config.screen_name)
		_song_due = was_first and talk.has_hint(place_config.song_name)
		game.scene_after_greeting()
	elif former == State.ANSWERING:
		game.on_speech_over()
	if _song_due and state == State.WAITING:
		_song_due = false
		say(talk.hint_lines(place_config.song_name))
		return
	refresh_cursor()

func _leave() -> void:
	state = State.LEAVING
	talk.clear()
	sounds.stop_all()
	finish_leaving(false)
	module.cursors.hide_cursor()
	if not _goes_inside:
		module.travel_home(place_config.place, true)
	elif place_config.inside_by_movie:
		module.travel_inside(place_config.place)
	else:
		module.replace_screen(place_config.inside_screen)

func _open_board() -> void:
	if _only_cuts():
		_end_speech()
		return
	match state:
		State.SOLVING:
			if game.solving_can_be_cut():
				go_inside()
		State.FAREWELL:
			_leave()
		State.GREETING:
			if is_first_greeting:
				return
			_end_speech()
			_open_overlay(OPTIONS_SCREEN)
		State.TALKING:
			_end_speech()
			_open_overlay(OPTIONS_SCREEN)
		State.ANSWERING:
			var solves = answer_solves
			_end_speech()
			if solves:
				if game.solving_can_be_cut():
					go_inside()
			else:
				_open_overlay(OPTIONS_SCREEN)
		State.WAITING:
			_open_overlay(OPTIONS_SCREEN)

func _open_overlay(screen_name: String) -> void:
	_state_before_overlay = state
	state = State.OVERLAY
	sounds.stop_all()
	refresh_cursor()
	module.show_screen(screen_name)

func _start_loop() -> void:
	sounds.stop(loop_handle)
	if loop_sound != "":
		loop_handle = sounds.play(loop_sound, TlcSoundChannel.Category.EFFECT, 0.0, true, RrfAssets.HUB_LOOP_PRIORITY)

func _region(spot_name: String) -> Dictionary:
	for region in place_config.regions:
		if region.spot == spot_name:
			return region
	return {}
