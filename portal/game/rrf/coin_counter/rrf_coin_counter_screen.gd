class_name RrfCoinCounterScreen
extends RrfScreen

enum State { CHOOSING, PAYING, TALKING_CHOOSING, TALKING_PAYING, HAND_UP, HAND_DOWN, GIVING_AGAIN, LEAVING, GREETING, SHOW }

const ACTIVITY = "coin_counter"
const PLACE_SCREEN = "store"
const PICTURE_SCREEN = "progress_picture"
const PROGRESS_SPOT = "progress"
const ARROW_SPOT = "arrow_"
const STAND_SPOT = "stand_"
const SLOT_SPOT = "slot"
const HAND_SPOT = "hand"
const CUP_SPOT = "cup"
const MACHINE_SPOT = "machine"
const EXIT_SPOT = "exit"
const PRESS_BUTTONS = [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]
const FIRST_PRINTABLE = 0x20
const EFFECT_PRIORITY = 5

var state = State.CHOOSING
var rules: RrfCoinCounterRules = null
var speeches: RrfCoinCounterSpeeches = null
var board: RrfCoinCounterBoard = null
var tags: RrfCoinCounterTags = null
var hand: RrfCoinCounterHand = null
var talk: RrfCoinCounterTalk = null
var intro: RrfCoinCounterIntro = null
var reward: RrfCoinCounterReward = null
var is_first_choice = false
var till: RrfCoinCounterTill = null
var _table: Dictionary = {}
var _pool: TlcSoundPool = null
var _suspend = RrfCoinCounterSuspend.new()
var _kept = Callable()

func enter() -> void:
	show_scene(RrfAssets.COIN_COUNTER_PALETTE, RrfAssets.COIN_COUNTER_BACKGROUND)
	_table = words().table(RrfAssets.TABLE_COIN_COUNTER)
	_pool = module.host.use_sound_pool()
	_pool.set_voice_count(RrfAssets.HUB_VOICE_COUNT)
	_pool.priority_interrupts = true
	for ii in range(RrfAssets.COIN_COUNTER_REGIONS.size() - 1, -1, -1):
		hotspots.add_rect(RrfAssets.COIN_COUNTER_REGIONS[ii].spot, RrfAssets.COIN_COUNTER_REGIONS[ii].rect)
	var thing_counts: Array[int] = []
	for key in RrfAssets.COIN_COUNTER_THING_SHEETS:
		thing_counts.append(stage.pack.sheet(key).cel_count)
	rules = RrfCoinCounterRules.create(_table, thing_counts, module.random_pick)
	speeches = RrfCoinCounterSpeeches.create(_table, module.random_pick)
	rules.deal(session().level(ACTIVITY))
	board = RrfCoinCounterBoard.create(self, rules)
	tags = RrfCoinCounterTags.create(self, rules)
	hand = RrfCoinCounterHand.create(self, rules, _table)
	talk = RrfCoinCounterTalk.create(self, _table, _pool)
	board.show_all()
	tags.show_choosing()
	intro = RrfCoinCounterIntro.create(self, board, talk, speeches, _table)
	reward = RrfCoinCounterReward.create(self, ACTIVITY, rules, board, talk, speeches, _table, _pool)
	till = RrfCoinCounterTill.create(self, _table)
	state = State.GREETING
	intro.start(ACTIVITY)
	module.cursors.show_cursor()
	refresh_cursor()

func exit() -> void:
	reward.clear()
	talk.clear()
	_pool.stop_all()

func on_tick() -> void:
	if state == State.LEAVING:
		return
	super()
	board.tick()
	reward.tick()
	talk.tick()
	if talk.is_speaking():
		return
	if state == State.TALKING_CHOOSING or state == State.TALKING_PAYING:
		_end_speech()
	elif state == State.GREETING:
		_finish_greeting()

func on_idle() -> void:
	if state == State.CHOOSING:
		_speak(speeches.idle(false, 0, 0), State.TALKING_CHOOSING)
	elif state == State.PAYING and rules.chosen() != RrfCoinCounterRules.NOTHING:
		_speak(speeches.idle(true, rules.paid(), rules.price(rules.chosen())), State.TALKING_PAYING)
	refresh_cursor()

func set_frozen(frozen: bool) -> void:
	super(frozen)
	if talk != null and state != State.LEAVING:
		_suspend.apply(frozen, self, rules, hand, talk, _pool)

func cursor_at(point: Vector2i) -> int:
	var spot = hotspots.spot_at(Vector2(point))
	if spot == EXIT_SPOT:
		return RrfAssets.CLOCK_EXIT_CURSOR
	if not _is_offered(spot, point):
		return RrfAssets.CursorNumber.ARROW
	for region in RrfAssets.COIN_COUNTER_REGIONS:
		if region.spot == spot:
			return region.cursor
	return RrfAssets.CursorNumber.ARROW

func is_waiting() -> bool:
	return state == State.CHOOSING or state == State.PAYING

func on_pointer(event: InputEventMouse) -> bool:
	super(event)
	if state == State.LEAVING:
		return true
	hand.carry_to(pointer_position)
	var button = event as InputEventMouseButton
	if button == null or not PRESS_BUTTONS.has(button.button_index):
		return true
	var is_touch = button.device == InputEvent.DEVICE_ID_EMULATION
	if not button.pressed:
		if is_touch and hand.is_dragged_to(pointer_position):
			_lift(pointer_position)
		return true
	hand.forget_touch()
	if _is_reward_cuttable():
		_cut_reward(_press.bind(pointer_position))
		return true
	var was_empty = rules.carried() == RrfCoinCounterRules.NOTHING
	_press(pointer_position)
	if is_touch and was_empty and rules.carried() != RrfCoinCounterRules.NOTHING:
		hand.remember_touch(pointer_position)
	return true

func can_toggle_options() -> bool:
	return super() and (accepts_options() or _is_reward_cuttable() or state in [State.TALKING_CHOOSING, State.TALKING_PAYING] or (state == State.GREETING and not intro.is_first_visit))

func on_key_event(event: InputEventKey) -> bool:
	restart_idle()
	if event.echo or state == State.LEAVING:
		return true
	var is_printable = event.unicode >= FIRST_PRINTABLE or (event.keycode >= KEY_SPACE and event.keycode <= KEY_ASCIITILDE)
	if event.ctrl_pressed:
		if event.keycode == KEY_P and _is_reward_cuttable():
			_cut_reward(module.show_screen.bind("options"))
			return true
		if event.keycode == KEY_P:
			_cut()
		super(event)
	elif event.keycode == KEY_ESCAPE:
		handle_back()
	elif is_printable:
		if _is_reward_cuttable():
			_cut_reward(Callable())
		else:
			_cut()
	return true

func handle_back() -> void:
	if _is_reward_cuttable():
		_cut_reward(_leave)
	elif state != State.LEAVING:
		_leave()

func accepts_options() -> bool:
	return state == State.CHOOSING or state == State.PAYING

func resumed_from_overlay() -> void:
	restart_idle()
	refresh_cursor()

func finish_leaving(_quitting: bool) -> void:
	if reward != null and reward.is_round_pending():
		reward.phase = RrfCoinCounterReward.Phase.NONE
		session().count_round(ACTIVITY)
	if session().has_active():
		session().save()

func _is_offered(spot: String, point: Vector2i) -> bool:
	var is_choosing = state == State.CHOOSING
	var is_resting = is_choosing or state == State.PAYING
	if spot.begins_with(ARROW_SPOT) or spot.begins_with(STAND_SPOT):
		return is_choosing and not rules.is_sold(_stand_of(spot))
	if spot == HAND_SPOT:
		return state == State.PAYING and rules.carried() == RrfCoinCounterRules.NOTHING and hand.kind_at(point) != RrfCoinCounterRules.NOTHING
	return is_resting and (spot == PROGRESS_SPOT or spot == CUP_SPOT or spot == MACHINE_SPOT)

func _press(point: Vector2i) -> void:
	var spot = hotspots.spot_at(Vector2(point))
	if spot == EXIT_SPOT:
		_leave()
		return
	_cut()
	if state == State.CHOOSING:
		_act_while_choosing(spot)
	elif state == State.PAYING:
		_act_while_paying(spot)
	refresh_cursor()

func _lift(point: Vector2i) -> void:
	var spot = hotspots.spot_at(Vector2(point))
	if state != State.PAYING and state != State.TALKING_PAYING:
		return
	if spot == SLOT_SPOT or spot == HAND_SPOT:
		_cut()
		_act_while_paying(spot)
		refresh_cursor()

func _is_reward_cuttable() -> bool:
	return state == State.SHOW and reward.is_round_pending()

func _cut_reward(kept: Callable) -> void:
	if not _kept.is_valid():
		_kept = kept
	reward.skip()

func _finish_greeting() -> void:
	intro.finish(ACTIVITY)
	is_first_choice = intro.is_first_visit
	state = State.CHOOSING
	refresh_cursor()

func _count_round() -> void:
	session().count_round(ACTIVITY)
	_deal()
	if session().due_hour() != 0:
		_kept = Callable()
	module.play_hour_movie(_finish_reward)

func _finish_reward() -> void:
	reward.phase = RrfCoinCounterReward.Phase.NONE
	talk.add_sounds(RrfHourMovie.completion_sounds(session(), ACTIVITY))
	talk.start()
	state = State.CHOOSING
	refresh_cursor()
	var kept = _kept
	_kept = Callable()
	if kept.is_valid():
		kept.call()

func _stand_of(spot: String) -> int:
	return int(spot.get_slice("_", 1))

func _act_while_choosing(spot: String) -> void:
	if spot.begins_with(ARROW_SPOT):
		_show_next_thing(_stand_of(spot))
	elif spot.begins_with(STAND_SPOT):
		_choose(_stand_of(spot))
	elif spot == CUP_SPOT:
		play_effect(RrfAssets.COIN_COUNTER_CUP_SOUND)
		board.press_cup()
	elif spot == MACHINE_SPOT:
		_speak(speeches.explanation(false), State.TALKING_CHOOSING)
	elif spot == PROGRESS_SPOT:
		module.show_screen(PICTURE_SCREEN)

func _act_while_paying(spot: String) -> void:
	if spot.begins_with(ARROW_SPOT) or spot.begins_with(STAND_SPOT):
		_refuse()
	elif spot == HAND_SPOT:
		_use_hand()
	elif spot == SLOT_SPOT:
		till.pay()
	elif spot == CUP_SPOT:
		till.return_coins()
	elif spot == MACHINE_SPOT:
		_speak(speeches.explanation(true), State.TALKING_PAYING)
	elif spot == PROGRESS_SPOT:
		module.show_screen(PICTURE_SCREEN)

func _show_next_thing(stand: int) -> void:
	if not rules.next_thing(stand):
		return
	board.show_thing(stand)
	board.press_arrow(stand)
	tags.show_choosing()
	play_effect(RrfAssets.COIN_COUNTER_ARROW_SOUND)

func _choose(stand: int) -> void:
	if not rules.choose(stand):
		return
	play_effect(RrfAssets.COIN_COUNTER_CHOSEN_SOUND)
	board.light(stand)
	board.show_arrows()
	tags.show_chosen(stand)
	state = State.HAND_UP
	talk.say(speeches.chosen(rules.price(stand), is_first_choice))
	is_first_choice = false
	talk.add_action(hand.rise())
	talk.add_step(start_paying)
	talk.start()

func start_paying() -> void:
	talk.rest_pose()
	state = State.PAYING
	refresh_cursor()

func _use_hand() -> void:
	if hand.put_back():
		play_effect(RrfAssets.COIN_COUNTER_PUT_BACK_SOUND)
		module.cursors.show_cursor()
	elif hand.take_at(pointer_position):
		play_effect(RrfAssets.COIN_COUNTER_TAKE_SOUND)
		module.cursors.hide_cursor()
	else:
		_refuse()

func finish_sale() -> void:
	talk.rest_pose()
	if rules.is_complete():
		state = State.SHOW
		reward.start(play_effect, _count_round)
		refresh_cursor()
		return
	state = State.CHOOSING
	refresh_cursor()

func _deal() -> void:
	rules.deal(session().level(ACTIVITY))
	board.show_all()
	tags.clear_paid()
	tags.show_choosing()

func _speak(clips: Array[int], speaking_state: State) -> void:
	state = speaking_state
	talk.say(clips)
	talk.start()

func _refuse() -> void:
	state = State.TALKING_PAYING
	talk.say_refusal()
	talk.start()

func _end_speech() -> void:
	talk.rest_pose()
	state = State.PAYING if state == State.TALKING_PAYING else State.CHOOSING
	refresh_cursor()

func _cut() -> void:
	if state == State.GREETING and not intro.is_first_visit:
		talk.clear()
		_finish_greeting()
		return
	if state != State.TALKING_CHOOSING and state != State.TALKING_PAYING:
		return
	var was_checking = till.pending_check
	talk.clear()
	_end_speech()
	if was_checking:
		till.check()
		talk.start()

func play_effect(sound_key: String) -> int:
	talk.requested.append(sound_key)
	return _pool.play(sound_key, TlcSoundChannel.Category.EFFECT, 0.0, false, EFFECT_PRIORITY)

func _leave() -> void:
	finish_leaving(false)
	state = State.LEAVING
	reward.clear()
	talk.clear()
	_pool.stop_all()
	hand.drop_carried()
	module.cursors.hide_cursor()
	module.show_screen(PLACE_SCREEN)
