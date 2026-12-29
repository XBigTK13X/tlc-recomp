class_name RrfWordProblemsScreen
extends RrfScreen

enum State { TELLING, WAITING, SPEAKING, SOLVED, LEAVING, GREETING, REWARD }

const ACTIVITY = "word_problems"
const PLACE_SCREEN = "store"
const PICTURE_SCREEN = "progress_picture"
const PROGRESS_SPOT = "progress"
const DOWN_SPOT = "down"
const UP_SPOT = "up"
const DONE_SPOT = "done"
const CUB_SPOT = "cub"
const PAPA_SPOT = "papa"
const EXIT_SPOT = "exit"
const PRESS_BUTTONS = [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]
const FIRST_PRINTABLE = 0x20
const EFFECT_PRIORITY = 5
const GREETING_REST_POSE = 0

var state = State.TELLING
var rules: RrfWordProblemsRules = null
var board: RrfWordProblemsBoard = null
var clipboard: RrfWordProblemsClipboard = null
var talk: RrfWordProblemsTalk = null
var reward: RrfWordProblemsReward = null
var is_first_greeting = false
var _table: Dictionary = {}
var _pool: TlcSoundPool = null

func enter() -> void:
	show_scene(RrfAssets.WORD_PROBLEMS_PALETTE, RrfAssets.WORD_PROBLEMS_BACKGROUND)
	_table = words().table(RrfAssets.TABLE_WORD_PROBLEMS)
	_pool = module.host.use_sound_pool()
	_pool.set_voice_count(RrfAssets.HUB_VOICE_COUNT)
	_pool.priority_interrupts = true
	for ii in range(RrfAssets.WORD_PROBLEMS_REGIONS.size() - 1, -1, -1):
		hotspots.add_rect(RrfAssets.WORD_PROBLEMS_REGIONS[ii].spot, RrfAssets.WORD_PROBLEMS_REGIONS[ii].rect)
	rules = RrfWordProblemsRules.create(_table, module.random_pick)
	talk = RrfWordProblemsTalk.create(self, _pool)
	board = RrfWordProblemsBoard.create(self, _table, talk, _pool)
	clipboard = RrfWordProblemsClipboard.create(self, _table)
	reward = RrfWordProblemsReward.create(self, ACTIVITY, rules, board, clipboard, talk)
	_deal()
	_greet()
	module.cursors.show_cursor()
	refresh_cursor()

func exit() -> void:
	talk.clear()
	_pool.stop_all()

func on_tick() -> void:
	if state == State.LEAVING:
		return
	super()
	clipboard.tick()
	talk.tick()
	if talk.is_speaking():
		return
	if state == State.TELLING or state == State.SPEAKING:
		_end_speech()
	elif state == State.GREETING:
		_finish_greeting()
	elif state == State.REWARD and reward.is_running:
		reward.count_round(_on_reward_counted)

func on_idle() -> void:
	if state == State.WAITING:
		state = State.SPEAKING
		talk.say(rules.verdict_speech(RrfWordProblemsRules.Verdict.NEEDS_NUMBER))
		talk.start()
		refresh_cursor()

func set_frozen(frozen: bool) -> void:
	super(frozen)
	if frozen and talk != null and state != State.WAITING:
		RrfWordProblemsSuspend.suspend(talk, _pool)

func cursor_at(point: Vector2i) -> int:
	var spot = hotspots.spot_at(Vector2(point))
	if spot == EXIT_SPOT:
		return RrfAssets.CLOCK_EXIT_CURSOR
	if state != State.WAITING:
		return RrfAssets.CursorNumber.ARROW
	for region in RrfAssets.WORD_PROBLEMS_REGIONS:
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
	return true

func can_toggle_options() -> bool:
	return super() and (state == State.WAITING or _can_cut())

func on_key_event(event: InputEventKey) -> bool:
	restart_idle()
	if event.echo or state == State.LEAVING:
		return true
	if event.ctrl_pressed:
		if event.keycode == KEY_P:
			_cut()
		super(event)
	elif event.keycode == KEY_ESCAPE:
		handle_back()
	elif _digit_of(event.keycode) >= 0:
		_cut()
		if state == State.WAITING:
			rules.type_digit(_digit_of(event.keycode))
			clipboard.show_answer(rules.entry())
	elif event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_BACKSPACE, KEY_UP, KEY_DOWN]:
		if state == State.WAITING:
			_act_on_key(event.keycode)
	elif event.unicode >= FIRST_PRINTABLE or (event.keycode >= KEY_SPACE and event.keycode <= KEY_ASCIITILDE):
		_cut()
	return true

func handle_back() -> void:
	if state != State.LEAVING:
		_leave()

func accepts_options() -> bool:
	return state == State.WAITING

func resumed_from_overlay() -> void:
	if state != State.WAITING:
		RrfWordProblemsSuspend.resume(talk)
	restart_idle()
	refresh_cursor()

func finish_leaving(_quitting: bool) -> void:
	if session().has_active():
		session().save()

func _digit_of(keycode: Key) -> int:
	if keycode >= KEY_0 and keycode <= KEY_9:
		return keycode - KEY_0
	if keycode >= KEY_KP_0 and keycode <= KEY_KP_9:
		return keycode - KEY_KP_0
	return -1

func _act_on_key(keycode: Key) -> void:
	if keycode == KEY_UP:
		_act(UP_SPOT)
	elif keycode == KEY_DOWN:
		_act(DOWN_SPOT)
	elif keycode == KEY_BACKSPACE:
		rules.erase()
		clipboard.show_answer(rules.entry())
	else:
		_act(DONE_SPOT)

func _act(spot: String) -> void:
	match spot:
		UP_SPOT:
			_step_answer(spot, 1, RrfAssets.WORD_PROBLEMS_UP_SOUND)
		DOWN_SPOT:
			_step_answer(spot, -1, RrfAssets.WORD_PROBLEMS_DOWN_SOUND)
		DONE_SPOT, PAPA_SPOT:
			_hand_in()
		CUB_SPOT:
			state = State.SPEAKING
			talk.say(rules.story(), _reveal)
			talk.start()
		PROGRESS_SPOT:
			module.cursors.show_cursor()
			module.show_screen(PICTURE_SCREEN)
			return
	refresh_cursor()

func _step_answer(spot: String, amount: int, sound_key: String) -> void:
	clipboard.press(spot)
	_play_effect(sound_key)
	rules.step(amount)
	clipboard.show_answer(rules.entry())

func _hand_in() -> void:
	var verdict = rules.confirm()
	if verdict != RrfWordProblemsRules.Verdict.NEEDS_NUMBER:
		clipboard.press(DONE_SPOT)
		_play_effect(RrfAssets.WORD_PROBLEMS_DONE_SOUND)
	var speech = rules.verdict_speech(verdict)
	if verdict == RrfWordProblemsRules.Verdict.RIGHT and rules.reward_due():
		state = State.REWARD
		talk.say(speech)
		reward.queue_show(_play_queued_effect)
	elif verdict == RrfWordProblemsRules.Verdict.RIGHT:
		state = State.SOLVED
		talk.say(speech)
		talk.add_sound(RrfAssets.WORD_PROBLEMS_BOARD_OUT_SOUND)
		talk.play_track(RrfAssets.WORD_PROBLEMS_STEP_BACK_TRACK)
		talk.add_action(board.roll_out())
		_queue_next_problem()
	else:
		state = State.SPEAKING
		talk.say(speech)
	talk.start()

func _queue_next_problem() -> void:
	talk.say(rules.between())
	talk.add_step(_next_problem)

func _on_reward_counted() -> void:
	state = State.SOLVED
	reward.queue_completion()
	_queue_next_problem()
	talk.start()
	refresh_cursor()

func _next_problem() -> void:
	talk.requested.clear()
	_deal()
	_tell()
	refresh_cursor()

func _deal() -> void:
	rules.deal(session().level(ACTIVITY), session().rounds(ACTIVITY))
	board.lay(rules.problem(), rules.groups())

func _greet() -> void:
	state = State.GREETING
	is_first_greeting = session().has_active() and session().is_first_visit(ACTIVITY)
	talk.say(rules.greeting(is_first_greeting))
	talk.start()

func _finish_greeting() -> void:
	is_first_greeting = false
	session().clear_first_visit(ACTIVITY)
	talk.rest()
	talk.cub.rest(GREETING_REST_POSE)
	_tell()
	talk.start()
	refresh_cursor()

func _can_cut() -> bool:
	if state == State.GREETING:
		return not is_first_greeting
	return state == State.SPEAKING

func _cut() -> void:
	if not _can_cut():
		return
	if state == State.GREETING:
		_finish_greeting()
	else:
		_end_speech()

func _tell() -> void:
	state = State.TELLING
	clipboard.set_problem(rules.problem())
	talk.say(rules.new_story())
	talk.add_action(board.roll_in())
	talk.play_track(RrfAssets.WORD_PROBLEMS_PEEK_TRACK)
	talk.say(rules.story(), _reveal)

func _reveal(reveal: int) -> void:
	if reveal < rules.problem().amounts.size():
		clipboard.show_amount(reveal)
	board.ring(rules.ringed(reveal))

func _end_speech() -> void:
	talk.rest()
	board.ring([])
	clipboard.show_answer(rules.entry())
	state = State.WAITING
	refresh_cursor()

func _play_queued_effect(sound_key: String) -> void:
	talk.requested.append(sound_key)
	_play_effect(sound_key)

func _play_effect(sound_key: String) -> void:
	_pool.play(sound_key, TlcSoundChannel.Category.EFFECT, 0.0, false, EFFECT_PRIORITY)

func _leave() -> void:
	state = State.LEAVING
	talk.clear()
	_pool.stop_all()
	finish_leaving(false)
	module.cursors.hide_cursor()
	module.show_screen(PLACE_SCREEN)
