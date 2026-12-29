class_name RrfFinaleScreen
extends RrfScreen

const SCREEN_NAME = "finale"
const PRESS_BUTTONS = [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]
const State = RrfFinaleRules.State
const Region = RrfFinaleRules.Region
const Action = RrfFinaleRules.Action

var rules = RrfFinaleRules.new()
var state = State.OPENING
var scene: RrfFinaleScene = null
var talk: RrfFinaleTalk = null
var film: RrfFinaleFilm = null
var sounds: TlcSoundPool = null
var quiet_ticks = 0
var _next_movie = ""
var _is_curtain_shut = false

func enter() -> void:
	show_scene(RrfAssets.FINALE_PALETTE, RrfAssets.FINALE_BACKGROUND)
	module.host.sound.stop()
	sounds = module.host.use_sound_pool()
	module.take_carried_music()
	sounds.stop_all()
	sounds.set_voice_count(RrfAssets.HUB_VOICE_COUNT)
	sounds.priority_interrupts = true
	film = RrfFinaleFilm.create(module.host)
	scene = RrfFinaleScene.create(self, sounds)
	talk = RrfFinaleTalk.create(self, module.clips(), sounds)
	talk.open(scene)

func exit() -> void:
	film.release()
	talk.release()
	scene.release()
	sounds.stop_all()

func is_first_visit() -> bool:
	return session().is_first_visit(SCREEN_NAME)

func on_tick() -> void:
	super()
	if state == State.QUESTION:
		return
	talk.tick()
	scene.tick()
	match state:
		State.OPENING:
			_tick_opening()
		State.WAITING:
			_tick_waiting()
		State.TALKING:
			_tick_talking()
		State.FIGURES_LEAVE:
			if not talk.main.is_busy():
				_start_film()
		State.CURTAIN_OPENS:
			if not talk.main.is_busy():
				scene.hide_curtain()
				state = State.FILM
		State.FILM:
			if RrfFinaleRules.curtain_must_close(film.frame(), film.frame_count()) or film.is_over:
				_close_curtain()
		State.CURTAIN_CLOSES:
			_tick_curtain_closes()
		State.FIGURES_COME:
			if not talk.main.is_busy():
				_wait()
		State.CORD_PULLED:
			if not scene.cord_queue.is_busy():
				_ask()
		State.FAREWELL:
			if not talk.main.is_busy() and film.player == null:
				_start_farewell_film()

func cursor_at(point: Vector2i) -> int:
	if RrfFinaleRules.region_at(point) == Region.BACKGROUND:
		return RrfAssets.CursorNumber.ARROW
	return RrfAssets.CursorNumber.POINTING

func zone_at(point: Vector2i) -> String:
	var region = RrfFinaleRules.region_at(point)
	return "" if region == Region.BACKGROUND else "region_%d" % region

func on_pointer(event: InputEventMouse) -> bool:
	pointer_position = Vector2i(event.position)
	if state == State.WAITING:
		_hover()
	var button = event as InputEventMouseButton
	if button != null and button.pressed and PRESS_BUTTONS.has(button.button_index):
		_press(RrfFinaleRules.region_at(pointer_position))
	return true

func on_key_event(event: InputEventKey) -> bool:
	if event.keycode == KEY_ESCAPE and not event.echo:
		handle_back()
	return true

func handle_back() -> void:
	match state:
		State.OPENING:
			if is_first_visit():
				module.ask_to_leave()
			else:
				_cut_opening()
		State.WAITING, State.TALKING:
			_pull_cord()
		State.FILM:
			_close_curtain()
		State.CORD_PULLED:
			_ask()
		State.FAREWELL:
			module.leave_game()

func resumed_from_overlay() -> void:
	if state == State.OPENING:
		talk.main.drop_started_clip()
		talk.song.clear()
		state = State.WAITING
		quiet_ticks = 0
		talk.rest_rabbit()
	elif state == State.QUESTION:
		talk.song.clear()
		_wait()

func take_farewell() -> bool:
	if state != State.QUESTION:
		return false
	state = State.FAREWELL
	talk.say_farewell()
	return true

func _press(region: int) -> void:
	match rules.press(state, region, is_first_visit()):
		Action.CUT:
			if state == State.OPENING:
				_cut_opening()
			else:
				talk.main.clear()
		Action.FILM:
			_press_figure(RrfFinaleRules.figure_of(region))
		Action.TALK:
			talk.speak()
			state = State.TALKING
		Action.SONG:
			talk.main.clear()
			talk.sing_pressed(module.random_pick)
		Action.LEAVE:
			_pull_cord()
		Action.CLOSE_CURTAIN:
			_close_curtain()
		Action.ASK:
			_ask()

func _tick_opening() -> void:
	if talk.main.is_busy():
		return
	session().clear_first_visit(SCREEN_NAME)
	_wait()

func _tick_waiting() -> void:
	talk.sing_while_waiting()
	_hover()
	if talk.main.is_busy():
		quiet_ticks = 0
		return
	if quiet_ticks == 0:
		talk.rest_rabbit()
	else:
		talk.blink_rabbit(module.random_pick)
	scene.show_blinks(rules.step_blinks(module.random_pick.random), RrfFinaleRules.region_at(pointer_position))
	quiet_ticks += 1
	if quiet_ticks >= RrfFinaleRules.REMINDER_TICKS:
		quiet_ticks = 0
		talk.remind(rules.next_reminder())

func _tick_talking() -> void:
	talk.sing_while_waiting()
	if not talk.main.is_busy():
		_wait()

func _tick_curtain_closes() -> void:
	if talk.main.is_busy():
		return
	if not _is_curtain_shut:
		_is_curtain_shut = true
		scene.show_closed_curtain()
	if not RrfFinaleRules.film_may_stop(film.frame(), film.frame_count(), film.is_over):
		return
	film.release()
	talk.show_listeners()
	talk.sing_after_film(module.random_pick)
	rules.restart_reminders()
	for ii in scene.figures.size():
		scene.figure_comes(talk.main, ii)
	talk.main.start_next()
	state = State.FIGURES_COME

func _wait() -> void:
	state = State.WAITING
	quiet_ticks = 0
	talk.rest_rabbit()
	_hover()

func _hover() -> void:
	var region = RrfFinaleRules.region_at(pointer_position)
	refresh_cursor()
	scene.point_figures(region)
	scene.point_cord(region == Region.CORD)

func _cut_opening() -> void:
	talk.release()
	_wait()

func _press_figure(figure_index: int) -> void:
	talk.release()
	scene.hide_blinks()
	_next_movie = rules.next_movie(RrfAssets.FINALE_FIGURES[figure_index].name)
	for ii in scene.figures.size():
		scene.figure_leaves(talk.main, ii)
	talk.main.start_next()
	state = State.FIGURES_LEAVE

func _start_film() -> void:
	scene.rest_cord()
	film.start(_next_movie, TlcMoviePlayer.Ending.HOLD, stage)
	talk.hide_listeners()
	talk.still_rabbit()
	scene.open_curtain(talk.main)
	talk.main.start_next()
	_is_curtain_shut = false
	state = State.CURTAIN_OPENS

func _close_curtain() -> void:
	scene.close_curtain(talk.main, module.clips())
	talk.main.start_next()
	state = State.CURTAIN_CLOSES

func _pull_cord() -> void:
	talk.main.clear()
	scene.hide_blinks()
	scene.pull_cord()
	state = State.CORD_PULLED

func _ask() -> void:
	state = State.QUESTION
	talk.release()
	scene.rest_cord()
	sounds.stop_all()
	module.ask_to_leave()

func _start_farewell_film() -> void:
	talk.release()
	scene.release()
	release_owned_nodes()
	module.cursors.hide_cursor()
	film.start(RrfAssets.FINALE_FAREWELL_MOVIE, TlcMoviePlayer.Ending.BLACK, null, module.leave_game)
