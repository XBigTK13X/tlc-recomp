class_name RrfWordBlendsScreen
extends RrfScreen

enum State { COMING_UP, ASKING, WAITING, EXPLAINING, RIGHT, WRONG, GOING_DOWN, LEAVING, GREETING, REWARD }

const ACTIVITY = "word_blends"
const PLACE_SCREEN = "treehouse"
const PICTURE_SCREEN = "progress_picture"
const OPTIONS_SCREEN = "options"
const PROGRESS_SPOT = "progress"
const OWL_SPOT = "owl"
const HELPER_SPOT = "helper"
const PLACE_SPOT_PREFIX = "place_"
const EXIT_SPOT = "exit"
const FIELD_CLICK_SOUND = "click_sound"
const FIELD_UP_SOUND = "up_sound"
const FIELD_DOWN_SOUND = "down_sound"
const PRESS_BUTTONS = [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]
const FIRST_PRINTABLE = 0x20
const EFFECT_PRIORITY = 5

var state = State.COMING_UP
var rules: RrfWordBlendsRules = null
var board: RrfWordBlendsBoard = null
var letters: RrfWordBlendsLetters = null
var talk: RrfWordBlendsTalk = null
var reward: RrfWordBlendsReward = null
var is_first_greeting = false
var _table: Dictionary = {}
var _pool: TlcSoundPool = null

func enter() -> void:
	show_scene(RrfAssets.WORD_BLENDS_PALETTE, RrfAssets.WORD_BLENDS_BACKGROUND)
	_table = words().table(RrfAssets.TABLE_WORD_BLENDS)
	_pool = module.host.use_sound_pool()
	_pool.set_voice_count(RrfAssets.HUB_VOICE_COUNT)
	_pool.priority_interrupts = true
	for ii in range(RrfAssets.WORD_BLENDS_REGIONS.size() - 1, -1, -1):
		hotspots.add_rect(RrfAssets.WORD_BLENDS_REGIONS[ii].spot, RrfAssets.WORD_BLENDS_REGIONS[ii].rect)
	rules = RrfWordBlendsRules.create(_table, module.random_pick, module.random_pick.random)
	var level = session().level(ACTIVITY)
	rules.explained(level)
	rules.deal(level)
	board = RrfWordBlendsBoard.create(self, _table, rules)
	letters = RrfWordBlendsLetters.create(self)
	talk = RrfWordBlendsTalk.create(self, _table, rules, board, _pool)
	reward = RrfWordBlendsReward.create(self, ACTIVITY, _table, rules, board)
	board.show_word()
	is_first_greeting = session().has_active() and session().is_first_visit(ACTIVITY)
	state = State.GREETING
	talk.say_greeting(is_first_greeting, level)
	module.cursors.show_cursor()
	refresh_cursor()

func exit() -> void:
	talk.clear()
	_pool.stop_all()

func on_tick() -> void:
	if state == State.LEAVING:
		return
	super()
	talk.tick()
	if state == State.COMING_UP or state == State.GOING_DOWN:
		if board.step():
			_finish_slide()
	elif state != State.WAITING and not talk.is_speaking():
		_finish_speech()

func on_idle() -> void:
	if state == State.WAITING:
		state = State.EXPLAINING
		talk.say_idle(session().level(ACTIVITY))
		refresh_cursor()

func set_frozen(frozen: bool) -> void:
	super(frozen)
	if frozen and talk != null and state != State.WAITING:
		RrfWordBlendsSuspend.suspend(talk, _pool)

func resumed_from_overlay() -> void:
	if state != State.WAITING:
		RrfWordBlendsSuspend.resume(talk, _can_cut())
	restart_idle()
	refresh_cursor()

func cursor_at(point: Vector2i) -> int:
	var spot = hotspots.spot_at(Vector2(point))
	if spot == EXIT_SPOT:
		return RrfAssets.CLOCK_EXIT_CURSOR
	if state != State.WAITING or (spot.begins_with(PLACE_SPOT_PREFIX) and not rules.is_open(_place_of(spot))):
		return RrfAssets.CursorNumber.ARROW
	for region in RrfAssets.WORD_BLENDS_REGIONS:
		if region.spot == spot:
			return region.cursor
	return RrfAssets.CursorNumber.ARROW

func is_waiting() -> bool:
	return state == State.WAITING

func on_pointer(event: InputEventMouse) -> bool:
	super(event)
	var button = event as InputEventMouseButton
	if state != State.LEAVING and button != null and button.pressed and PRESS_BUTTONS.has(button.button_index):
		_press(hotspots.spot_at(Vector2(pointer_position)))
	return true

func can_toggle_options() -> bool:
	return super() and (state == State.WAITING or _can_cut())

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

func _press(spot: String) -> void:
	if spot == EXIT_SPOT:
		_leave()
		return
	_cut()
	if state == State.WAITING:
		_act(spot)
	refresh_cursor()

func _act(spot: String) -> void:
	if spot == OWL_SPOT:
		state = State.EXPLAINING
		talk.say_hint(session().level(ACTIVITY))
	elif spot == HELPER_SPOT:
		state = State.EXPLAINING
		talk.say_explanation(session().level(ACTIVITY))
	elif spot == PROGRESS_SPOT:
		module.show_screen(PICTURE_SCREEN)
	elif spot.begins_with(PLACE_SPOT_PREFIX):
		_choose(_place_of(spot))

func _place_of(spot: String) -> int:
	return int(spot.trim_prefix(PLACE_SPOT_PREFIX))

func _choose(place: int) -> void:
	var verdict = rules.choose(place)
	if verdict == RrfWordBlendsRules.Verdict.REFUSED:
		return
	_play_effect(FIELD_CLICK_SOUND)
	letters.show_letters(rules.letters())
	state = State.RIGHT if verdict == RrfWordBlendsRules.Verdict.RIGHT else State.WRONG
	talk.say_answer(verdict)

func _can_cut() -> bool:
	if state == State.GREETING:
		return not is_first_greeting
	return state == State.EXPLAINING or state == State.REWARD

func _cut() -> void:
	if _can_cut():
		_finish_speech()

func _ask_for_board() -> void:
	_cut()
	if state == State.WAITING:
		talk.clear()
		_pool.stop_all()
		module.cursors.show_cursor()
		module.show_screen(OPTIONS_SCREEN)
	refresh_cursor()

func _wait() -> void:
	talk.rest()
	state = State.WAITING

func _finish_speech() -> void:
	if state == State.GREETING:
		is_first_greeting = false
		session().clear_first_visit(ACTIVITY)
		talk.rest()
		_slide(true)
	elif state == State.REWARD:
		reward.finish(talk, _on_reward_done)
	elif state == State.RIGHT:
		talk.rest()
		rules.settle()
		letters.clear()
		_slide(false)
	else:
		if state == State.WRONG:
			rules.settle()
			letters.clear()
		_wait()
	refresh_cursor()

func _slide(up: bool) -> void:
	state = State.COMING_UP if up else State.GOING_DOWN
	board.slide(up)
	_play_effect(FIELD_UP_SOUND if up else FIELD_DOWN_SOUND)

func _on_reward_done() -> void:
	_slide(false)
	reward.complete(talk)
	refresh_cursor()

func _finish_slide() -> void:
	if state == State.COMING_UP and reward.is_due:
		state = State.REWARD
		reward.speak(talk)
	elif state == State.COMING_UP:
		state = State.ASKING
		talk.say_asking(session().level(ACTIVITY))
	else:
		_next_word()
	refresh_cursor()

func _next_word() -> void:
	rules.deal(session().level(ACTIVITY))
	if not reward.is_ending and rules.finish_word():
		reward.count_round()
	else:
		reward.is_ending = false
		board.show_word()
	_slide(true)

func _play_effect(field: String) -> void:
	_pool.play(str(_table[field]), TlcSoundChannel.Category.EFFECT, 0.0, false, EFFECT_PRIORITY)

func _leave() -> void:
	state = State.LEAVING
	talk.clear()
	_pool.stop_all()
	finish_leaving(false)
	module.cursors.hide_cursor()
	module.show_screen(PLACE_SCREEN)
