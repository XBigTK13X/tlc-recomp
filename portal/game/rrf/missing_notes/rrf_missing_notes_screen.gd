class_name RrfMissingNotesScreen
extends RrfScreen

enum State { PLAYING, WAITING, PRESSED, SOLVED, LEAVING, GREETING, SPEAKING }

const ACTIVITY = "missing_notes"
const PLACE_SCREEN = "studio"
const OPTIONS_SCREEN = "options"
const PICTURE_SCREEN = "progress_picture"
const PROGRESS_SPOT = "progress"
const MAT_SPOT = "mat"
const KEYS_SPOT = "keys"
const PIERRE_SPOT = "pierre"
const EXIT_SPOT = "exit"
const PRESS_BUTTONS = [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]
const PRESSED_TICKS = 3
const EFFECT_PRIORITY = 5
const FIRST_PRINTABLE = 0x20

var state = State.PLAYING
var rules: RrfMissingNotesRules = null
var speeches: RrfMissingNotesSpeeches = null
var board: RrfMissingNotesBoard = null
var talk: RrfMissingNotesTalk = null
var playing: RrfMissingNotesPlaying = null
var reward: RrfMissingNotesReward = null
var is_first_greeting = false
var effects: Array[String] = []
var _table: Dictionary = {}
var _pool: TlcSoundPool = null

func enter() -> void:
	show_scene(RrfAssets.MISSING_NOTES_PALETTE, RrfAssets.MISSING_NOTES_BACKGROUND)
	_table = words().table(RrfAssets.TABLE_MISSING_NOTES)
	_pool = module.host.use_sound_pool()
	_pool.set_voice_count(RrfAssets.HUB_VOICE_COUNT)
	_pool.priority_interrupts = true
	for ii in range(RrfAssets.MISSING_NOTES_REGIONS.size() - 1, -1, -1):
		hotspots.add_rect(RrfAssets.MISSING_NOTES_REGIONS[ii].spot, RrfAssets.MISSING_NOTES_REGIONS[ii].rect)
	rules = RrfMissingNotesRules.create(_table, module.random_pick)
	speeches = RrfMissingNotesSpeeches.create(_table, module.random_pick)
	board = RrfMissingNotesBoard.create(self)
	talk = RrfMissingNotesTalk.create(self, _pool, str(_table["playing_track"]))
	playing = RrfMissingNotesPlaying.create(rules, board, talk, _table, _play_effect)
	reward = RrfMissingNotesReward.create(self, ACTIVITY, rules, speeches, talk)
	module.cursors.show_cursor()
	_deal()
	_greet()

func exit() -> void:
	talk.clear()
	_pool.stop_all()

func on_tick() -> void:
	if state == State.LEAVING:
		return
	super()
	talk.tick()
	board.step_arrow(state == State.WAITING)
	if not talk.is_speaking():
		_finish_speech()

func on_idle() -> void:
	if state == State.WAITING:
		_speak(speeches.idle())

func set_frozen(frozen: bool) -> void:
	super(frozen)
	if frozen and talk != null and state != State.LEAVING:
		RrfMissingNotesSuspend.suspend(talk, _pool)

func resumed_from_overlay() -> void:
	RrfMissingNotesSuspend.resume(talk)
	restart_idle()
	refresh_cursor()

func picture_closed() -> void:
	resumed_from_overlay()

func cursor_at(point: Vector2i) -> int:
	var spot = hotspots.spot_at(Vector2(point))
	if spot == EXIT_SPOT:
		return RrfAssets.CLOCK_EXIT_CURSOR
	if state != State.WAITING or (spot == KEYS_SPOT and board.key_at(point) == RrfMissingNotesBoard.NO_KEY):
		return RrfAssets.CursorNumber.ARROW
	for region in RrfAssets.MISSING_NOTES_REGIONS:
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
	if state == State.WAITING:
		_act(spot)
	refresh_cursor()
	return true

func can_toggle_options() -> bool:
	return super() and (state == State.WAITING or state == State.SPEAKING or (state == State.GREETING and not is_first_greeting))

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
	board.lay(rules.shown())

func _greet() -> void:
	state = State.GREETING
	is_first_greeting = session().has_active() and session().is_first_visit(ACTIVITY)
	talk.say(speeches.greeting(is_first_greeting))
	refresh_cursor()

func _end_greeting() -> void:
	is_first_greeting = false
	session().clear_first_visit(ACTIVITY)
	talk.rest()
	_start_phrase()

func _start_phrase() -> void:
	rules.begin()
	_play_row()

func _finish_speech() -> void:
	match state:
		State.GREETING:
			_end_greeting()
		State.SPEAKING:
			talk.rest()
			_wait()
		State.SOLVED:
			reward.finish(_deal, _start_phrase)

func _cut() -> void:
	var is_later_greeting = state == State.GREETING and not is_first_greeting
	if not is_later_greeting and state != State.SPEAKING:
		return
	talk.clear()
	talk.rest()
	if is_later_greeting:
		_end_greeting()
	else:
		_wait()

func _act(spot: String) -> void:
	if spot == KEYS_SPOT:
		_press(board.key_at(pointer_position))
	elif spot == PIERRE_SPOT:
		_play_row()
	elif spot == MAT_SPOT:
		_speak(speeches.help(session().level(ACTIVITY)))
	elif spot == PROGRESS_SPOT:
		module.show_screen(PICTURE_SCREEN)

func _ask_for_board() -> void:
	_cut()
	if state == State.WAITING:
		module.cursors.show_cursor()
		module.show_screen(OPTIONS_SCREEN)
	refresh_cursor()

func _speak(speech: Array[Dictionary]) -> void:
	state = State.SPEAKING
	talk.say(speech)
	refresh_cursor()

func _play_row() -> void:
	state = State.PLAYING
	board.hide_arrow()
	talk.say(speeches.opening(rules.phrase()))
	playing.enqueue(_wait)
	talk.start()
	refresh_cursor()

func _wait() -> void:
	state = State.WAITING
	board.show_arrow(rules.current())
	refresh_cursor()

func _press(key: int) -> void:
	if key == RrfMissingNotesBoard.NO_KEY:
		return
	var is_right = rules.press(key)
	state = State.PRESSED
	board.press_key(key)
	if is_right:
		board.light(rules.current())
		_play_effect(str(_table["note_sounds"][key]))
		talk.gesture(str(speeches.note_gesture(key)))
	else:
		_play_effect(str(_table["wrong_sounds"][key]))
	talk.add_action(RrfQueueAction.counted(PRESSED_TICKS, func(): pass, func(_tick_number: int): pass))
	talk.add_action(RrfQueueAction.create(_release))
	talk.start()

func _release() -> void:
	var outcome = rules.resolve()
	board.release()
	if outcome == RrfMissingNotesRules.Outcome.COMPLETE:
		_complete()
		return
	if outcome == RrfMissingNotesRules.Outcome.WRONG:
		talk.say(speeches.wrong())
	_wait()

func _complete() -> void:
	state = State.SOLVED
	board.hide_arrow()
	reward.start()
	refresh_cursor()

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
