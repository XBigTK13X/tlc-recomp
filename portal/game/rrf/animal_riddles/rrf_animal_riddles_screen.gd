class_name RrfAnimalRiddlesScreen
extends RrfScreen

enum State { TELLING, WAITING, LEAVING, GREETING, SPEAKING, SOLVED }

const ACTIVITY = "animal_riddles"
const PLACE_SCREEN = "workshop"
const OPTIONS_SCREEN = "options"
const PICTURE_SCREEN = "progress_picture"
const EXIT_SPOT = "exit"
const BABS_SPOT = "babs"
const PROGRESS_SPOT = "progress"
const FIRST_PRINTABLE = 0x20
const BUTTON_SPOT_PREFIX = "button_"
const PRESS_BUTTONS = [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]
const EFFECT_PRIORITY = 5
const LOOP_PRIORITY = 6

var state = State.TELLING
var rules: RrfAnimalRiddlesRules = null
var machine: RrfAnimalRiddlesMachine = null
var board: RrfAnimalRiddlesBoard = null
var talk: RrfAnimalRiddlesTalk = null
var reward: RrfAnimalRiddlesReward = null
var is_first_greeting = false
var effects: Array[String] = []
var loop_handle = TlcSoundPool.NO_HANDLE
var _pool: TlcSoundPool = null

func enter() -> void:
	show_scene(RrfAssets.ANIMAL_RIDDLES_PALETTE, RrfAssets.ANIMAL_RIDDLES_BACKGROUND)
	var table = words().table(RrfAssets.TABLE_ANIMAL_RIDDLES)
	_pool = module.host.use_sound_pool()
	_pool.set_voice_count(RrfAssets.HUB_VOICE_COUNT)
	_pool.priority_interrupts = true
	for ii in range(RrfAssets.ANIMAL_RIDDLES_REGIONS.size() - 1, -1, -1):
		hotspots.add_rect(RrfAssets.ANIMAL_RIDDLES_REGIONS[ii].spot, RrfAssets.ANIMAL_RIDDLES_REGIONS[ii].rect)
	rules = RrfAnimalRiddlesRules.create(table, module.random_pick)
	talk = RrfAnimalRiddlesTalk.create(self, _pool)
	board = RrfAnimalRiddlesBoard.create(self)
	machine = RrfAnimalRiddlesMachine.create(board.boxes, table["line_throw"], table["log_throw"])
	talk.show_button = _show_button
	reward = RrfAnimalRiddlesReward.create(self, ACTIVITY, rules, machine, board, talk, _play_effect)
	_deal()
	_keep_loop()
	is_first_greeting = session().has_active() and session().is_first_visit(ACTIVITY)
	state = State.GREETING
	talk.say(rules.greeting(is_first_greeting))
	module.cursors.show_cursor()
	refresh_cursor()

func exit() -> void:
	talk.clear()
	_pool.stop_all()

func on_tick() -> void:
	if state == State.LEAVING:
		return
	super()
	board.step_fixtures()
	for event in machine.tick(state == State.WAITING):
		_handle(event)
	board.draw(machine)
	talk.tick()
	if not talk.is_speaking():
		_finish_speech()
	_keep_loop()

func on_idle() -> void:
	if state == State.WAITING:
		state = State.SPEAKING
		talk.say(rules.idle_speech())
		refresh_cursor()

func set_frozen(frozen: bool) -> void:
	super(frozen)
	if frozen and talk != null and state != State.LEAVING:
		RrfAnimalRiddlesSuspend.suspend(talk, _pool)
		loop_handle = TlcSoundPool.NO_HANDLE

func resumed_from_overlay() -> void:
	RrfAnimalRiddlesSuspend.resume(talk)
	restart_idle()
	refresh_cursor()

func picture_closed() -> void:
	resumed_from_overlay()

func cursor_at(point: Vector2i) -> int:
	var spot = hotspots.spot_at(Vector2(point))
	if spot == EXIT_SPOT:
		return RrfAssets.CLOCK_EXIT_CURSOR
	if state != State.WAITING:
		return RrfAssets.CursorNumber.ARROW
	for region in RrfAssets.ANIMAL_RIDDLES_REGIONS:
		if region.spot == spot:
			return region.cursor
	return RrfAssets.CursorNumber.ARROW

func is_waiting() -> bool:
	return state == State.WAITING

func on_pointer(event: InputEventMouse) -> bool:
	super(event)
	var button = event as InputEventMouseButton
	if state == State.LEAVING or button == null or not button.pressed or not PRESS_BUTTONS.has(button.button_index):
		return true
	var spot = hotspots.spot_at(Vector2(pointer_position))
	if spot == EXIT_SPOT:
		_leave()
		return true
	_cut()
	if _accepts_action():
		_act(spot)
	refresh_cursor()
	return true

func can_toggle_options() -> bool:
	return super() and (_accepts_action() or state == State.SPEAKING or (state == State.GREETING and not is_first_greeting))

func on_key_event(event: InputEventKey) -> bool:
	restart_idle()
	if event.echo or state == State.LEAVING:
		return true
	if event.ctrl_pressed:
		if event.keycode == KEY_P:
			_ask_for_board()
	elif event.keycode == KEY_ESCAPE:
		handle_back()
	elif event.unicode >= FIRST_PRINTABLE or (event.keycode >= KEY_SPACE and event.keycode <= KEY_ASCIITILDE):
		_cut()
		refresh_cursor()
	return true

func handle_back() -> void:
	if state != State.LEAVING:
		_leave()

func finish_leaving(_quitting: bool) -> void:
	if session().has_active():
		session().save()

func _deal() -> void:
	rules.deal(session().level(ACTIVITY))
	machine.load_animals(rules.animals())
	board.reset_animals()
	board.draw(machine)

func _tell() -> void:
	state = State.TELLING
	board.show_text(rules.text())
	talk.say(rules.riddle_speech())
	refresh_cursor()

func _wait() -> void:
	state = State.WAITING
	refresh_cursor()

func _finish_speech() -> void:
	match state:
		State.GREETING:
			_end_greeting()
		State.TELLING, State.SPEAKING:
			talk.rest()
			_wait()
		State.SOLVED:
			reward.finish(_deal, _on_reward_done)
		State.WAITING:
			if machine.is_solved():
				state = State.SOLVED
				reward.start()
				refresh_cursor()

func _end_greeting() -> void:
	is_first_greeting = false
	session().clear_first_visit(ACTIVITY)
	talk.rest()
	_tell()

func _on_reward_done() -> void:
	reward.say_completion()
	_tell()

func _cut() -> void:
	var is_later_greeting = state == State.GREETING and not is_first_greeting
	if not is_later_greeting and state != State.SPEAKING:
		return
	talk.clear()
	talk.rest()
	board.release_button()
	if is_later_greeting:
		_end_greeting()
	else:
		_wait()

func _accepts_action() -> bool:
	return state == State.WAITING and (talk.is_speaking() or not machine.is_solved())

func _act(spot: String) -> void:
	if spot.begins_with(BUTTON_SPOT_PREFIX):
		_press(spot.trim_prefix(BUTTON_SPOT_PREFIX).to_int())
	elif spot == BABS_SPOT:
		state = State.SPEAKING
		talk.say(rules.help_speech())
	elif spot == PROGRESS_SPOT:
		module.show_screen(PICTURE_SCREEN)

func _ask_for_board() -> void:
	_cut()
	if _accepts_action():
		module.cursors.show_cursor()
		module.show_screen(OPTIONS_SCREEN)
	refresh_cursor()

func _show_button(column: int) -> void:
	board.press_button(column)
	_play_effect(RrfAssets.ANIMAL_RIDDLES_BUTTON_SOUND)

func _press(column: int) -> void:
	if board.is_button_down():
		return
	board.press_button(column, RrfAnimalRiddlesBoard.CLICK_TICKS)
	_play_effect(RrfAssets.ANIMAL_RIDDLES_BUTTON_SOUND)
	var pressed = machine.press(column)
	board.open_flaps(column, pressed.opened)
	if not pressed.threw.is_empty():
		_play_effect(RrfAssets.ANIMAL_RIDDLES_THROW_SOUND)
	elif not pressed.opened.is_empty():
		_play_effect(RrfAssets.ANIMAL_RIDDLES_EMPTY_FLAP_SOUND)

func _handle(event: Dictionary) -> void:
	var moved = machine.animals()[event.place]
	board.apply(event, moved)
	match event.event:
		"found":
			_play_effect(RrfAssets.ANIMAL_RIDDLES_RIGHT_SOUNDS[event.order])
			talk.say(rules.found_speech(moved.animal))
		"refused":
			talk.say(rules.refused_speech())
		"claw_down":
			_play_effect(RrfAssets.ANIMAL_RIDDLES_CLAW_DOWN_SOUND)
		"claw_up":
			_play_effect(RrfAssets.ANIMAL_RIDDLES_CLAW_UP_SOUND)

func _keep_loop() -> void:
	var is_entering = loop_handle == TlcSoundPool.NO_HANDLE
	if is_entering or (state == State.WAITING and not _pool.is_active(loop_handle)):
		loop_handle = _pool.play(RrfAssets.ANIMAL_RIDDLES_LOOP_SOUND, TlcSoundChannel.Category.EFFECT, 0.0, true, LOOP_PRIORITY)

func _play_effect(sound_key: String) -> void:
	effects.append(sound_key)
	_pool.play(sound_key, TlcSoundChannel.Category.EFFECT, 0.0, false, EFFECT_PRIORITY)

func _leave() -> void:
	state = State.LEAVING
	talk.clear()
	_pool.stop_all()
	finish_leaving(false)
	module.cursors.hide_cursor()
	module.show_screen(PLACE_SCREEN)
