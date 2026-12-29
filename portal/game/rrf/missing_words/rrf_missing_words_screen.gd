class_name RrfMissingWordsScreen
extends RrfScreen

enum State { WAITING, TALKING, ONE_PHRASE, TURNING, LEAVING, GREETING, REWARD }

const ACTIVITY = "missing_words"
const PLACE_SCREEN = "treehouse"
const OPTIONS_SCREEN = "options"
const PICTURE_SCREEN = "progress_picture"
const PROGRESS_SPOT = "progress"
const OWL_SPOT = "owl"
const PAGE_SPOT = "page"
const LIST_SPOT = "list"
const EXIT_SPOT = "exit"
const FIELD_TAKE_SOUND = "take_sound"
const FIELD_DROP_SOUND = "drop_sound"
const FIELD_PAGE_TURN_SOUND = "page_turn_sound"
const PRESS_BUTTONS = [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]
const FIRST_PRINTABLE = 0x20
const EFFECT_PRIORITY = 5
const NO_POINT = Vector2i(-1, -1)

var state = State.WAITING
var rules: RrfMissingWordsRules = null
var page: RrfMissingWordsPage = null
var board: RrfMissingWordsBoard = null
var talk: RrfMissingWordsTalk = null
var page_turn: RrfMissingWordsPageTurn = null
var reward: RrfMissingWordsReward = null
var is_first_greeting = false
var _table: Dictionary = {}
var _pool: TlcSoundPool = null
var _after_turn = ""
var _touch_pick_point = NO_POINT

func enter() -> void:
	show_scene(RrfAssets.MISSING_WORDS_PALETTE, RrfAssets.MISSING_WORDS_BACKGROUND)
	_table = words().table(RrfAssets.TABLE_MISSING_WORDS)
	_pool = module.host.use_sound_pool()
	_pool.set_voice_count(RrfAssets.HUB_VOICE_COUNT)
	_pool.priority_interrupts = true
	for ii in range(RrfAssets.MISSING_WORDS_REGIONS.size() - 1, -1, -1):
		hotspots.add_rect(RrfAssets.MISSING_WORDS_REGIONS[ii].spot, RrfAssets.MISSING_WORDS_REGIONS[ii].rect)
	rules = RrfMissingWordsRules.create(_table, module.random_pick, module.random_pick.random)
	rules.deal_story(session().level(ACTIVITY))
	var font = stage.pack.font(RrfAssets.MISSING_WORDS_FONT)
	page = RrfMissingWordsPage.create(self, rules, font)
	board = RrfMissingWordsBoard.create(self, rules, page, font)
	talk = RrfMissingWordsTalk.create(self, _table, rules, page, _pool)
	reward = RrfMissingWordsReward.create(self, ACTIVITY)
	is_first_greeting = session().has_active() and session().is_first_visit(ACTIVITY)
	state = State.GREETING
	talk.say_greeting(is_first_greeting)
	refresh_cursor()

func exit() -> void:
	talk.clear()
	_pool.stop_all()

func on_tick() -> void:
	if state == State.LEAVING:
		return
	super()
	if state == State.TURNING:
		if page_turn.step():
			_finish_turn()
		return
	talk.tick()
	if talk.is_speaking():
		return
	if state == State.REWARD:
		reward.finish_speech(talk, _on_reward_done)
	elif state == State.GREETING or state == State.TALKING or state == State.ONE_PHRASE:
		_end_speech()

func on_idle() -> void:
	if state == State.WAITING:
		state = State.TALKING
		talk.say_idle()
		refresh_cursor()

func set_frozen(frozen: bool) -> void:
	super(frozen)
	if board != null:
		board.set_covered(frozen)

func cursor_at(point: Vector2i) -> int:
	var spot = hotspots.spot_at(Vector2(point))
	if spot == EXIT_SPOT:
		return RrfAssets.CLOCK_EXIT_CURSOR
	if state != State.WAITING:
		return RrfAssets.CursorNumber.ARROW
	if spot == PAGE_SPOT:
		var blank = page.blank_at(point)
		var is_filled = blank != RrfMissingWordsRules.NOTHING and rules.placed(blank) != RrfMissingWordsRules.NOTHING
		return RrfAssets.CursorNumber.POINTING if is_filled else RrfAssets.CursorNumber.ARROW
	if spot == LIST_SPOT:
		return RrfAssets.CursorNumber.ARROW if board.word_at(point) == RrfMissingWordsRules.NOTHING else RrfAssets.CursorNumber.POINTING
	for region in RrfAssets.MISSING_WORDS_REGIONS:
		if region.spot == spot:
			return region.cursor
	return RrfAssets.CursorNumber.ARROW

func refresh_cursor() -> void:
	super()
	if rules.carried() == RrfMissingWordsRules.NOTHING:
		module.cursors.show_cursor()
	else:
		module.cursors.hide_cursor()

func is_waiting() -> bool:
	return state == State.WAITING

func on_pointer(event: InputEventMouse) -> bool:
	super(event)
	if state == State.LEAVING:
		return true
	board.carry_to(pointer_position)
	var button = event as InputEventMouseButton
	if button == null or not PRESS_BUTTONS.has(button.button_index):
		return true
	var is_touch = button.device == InputEvent.DEVICE_ID_EMULATION
	if button.pressed:
		var was_empty = rules.carried() == RrfMissingWordsRules.NOTHING
		_touch_pick_point = NO_POINT
		_press(hotspots.spot_at(Vector2(pointer_position)), pointer_position, _blank_margin(is_touch))
		if is_touch and was_empty and rules.carried() != RrfMissingWordsRules.NOTHING:
			_touch_pick_point = pointer_position
	elif is_touch:
		_lift(pointer_position)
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
		if _can_cut():
			_end_speech()
	return true

func handle_back() -> void:
	if state != State.LEAVING:
		_press(EXIT_SPOT, pointer_position)

func resumed_from_overlay() -> void:
	if _is_locked():
		talk.drop_current()
	elif _can_cut():
		_end_speech()
	elif state == State.WAITING:
		talk.clear()
	restart_idle()
	refresh_cursor()

func finish_leaving(_quitting: bool) -> void:
	if session().has_active():
		session().save()

func _is_locked() -> bool:
	return state == State.REWARD or (state == State.GREETING and is_first_greeting)

func _can_cut() -> bool:
	if state == State.GREETING:
		return not is_first_greeting
	return state == State.TALKING or state == State.ONE_PHRASE

func _blank_margin(is_touch: bool) -> int:
	return RrfAssets.MISSING_WORDS_TOUCH_BLANK_MARGIN if is_touch else 0

func _lift(point: Vector2i) -> void:
	var picked_at = _touch_pick_point
	_touch_pick_point = NO_POINT
	if picked_at == NO_POINT or state != State.WAITING or rules.carried() == RrfMissingWordsRules.NOTHING:
		return
	if Vector2(point - picked_at).length() <= RrfAssets.MISSING_WORDS_TOUCH_DRAG_DISTANCE:
		return
	var spot = hotspots.spot_at(Vector2(point))
	if spot == LIST_SPOT or page.blank_near(point, _blank_margin(true)) != RrfMissingWordsRules.NOTHING:
		_act_carrying(spot, point, _blank_margin(true))
		refresh_cursor()

func _press(spot: String, point: Vector2i, blank_margin: int = 0) -> void:
	if _is_locked():
		if spot == EXIT_SPOT:
			_leave()
		return
	if _can_cut():
		_end_speech()
		if state == State.TURNING and spot != EXIT_SPOT:
			return
	if state == State.TURNING:
		if spot == EXIT_SPOT:
			_after_turn = EXIT_SPOT
		return
	_act(spot, point, blank_margin)

func _act(spot: String, point: Vector2i, blank_margin: int) -> void:
	if spot == EXIT_SPOT:
		_leave()
		return
	if spot == OWL_SPOT:
		state = State.TALKING
		talk.say_explanation()
	elif spot == PROGRESS_SPOT:
		module.cursors.show_cursor()
		module.show_screen(PICTURE_SCREEN)
		return
	elif rules.carried() != RrfMissingWordsRules.NOTHING:
		_act_carrying(spot, point, blank_margin)
	elif spot == LIST_SPOT:
		var word = board.word_at(point)
		if rules.pick_up(word):
			talk.say_word(word)
			board.refresh()
	elif spot == PAGE_SPOT:
		_act_on_page(point)
	refresh_cursor()

func _act_carrying(spot: String, point: Vector2i, blank_margin: int) -> void:
	if spot == LIST_SPOT:
		rules.put_back()
		_play_effect(FIELD_TAKE_SOUND)
		board.refresh()
		return
	var blank = page.blank_near(point, blank_margin)
	if blank == RrfMissingWordsRules.NOTHING:
		return
	var word = rules.carried()
	var verdict = rules.place(blank)
	if verdict == RrfMissingWordsRules.Verdict.REFUSED:
		return
	_play_effect(FIELD_DROP_SOUND)
	board.refresh()
	state = State.TALKING
	talk.say_verdict(verdict, word)
	if verdict == RrfMissingWordsRules.Verdict.RIGHT and _is_page_complete():
		talk.say_reading()

func _act_on_page(point: Vector2i) -> void:
	var blank = page.blank_at(point)
	if blank != RrfMissingWordsRules.NOTHING and rules.take(blank):
		_play_effect(FIELD_TAKE_SOUND)
		board.refresh()
		return
	var phrase = page.phrase_at(point)
	if phrase == RrfMissingWordsRules.NOTHING:
		return
	state = State.ONE_PHRASE
	talk.say_phrase(phrase)

func _is_page_complete() -> bool:
	for blank in RrfMissingWordsRules.BLANK_COUNT:
		if rules.placed(blank) == RrfMissingWordsRules.NOTHING:
			return false
	return rules.settle()

func _end_speech() -> void:
	if state == State.GREETING:
		is_first_greeting = false
		session().clear_first_visit(ACTIVITY)
	talk.rest()
	state = State.WAITING
	if _is_page_complete():
		_turn_page()
	else:
		rules.settle()
		board.refresh()
	refresh_cursor()

func _turn_page() -> void:
	state = State.TURNING
	var old_image = page.image_with_words(board)
	board.hide_blanks()
	if rules.next_page():
		reward.count_round()
		rules.deal_story(session().level(ACTIVITY))
	_play_effect(FIELD_PAGE_TURN_SOUND)
	page_turn = RrfMissingWordsPageTurn.start(self, page, board, _table[RrfMissingWordsPageTurn.FIELD_TURN_RECTS], old_image)

func _finish_turn() -> void:
	page_turn = null
	state = State.WAITING
	var next = _after_turn
	_after_turn = ""
	refresh_cursor()
	if next == EXIT_SPOT:
		_leave()
	elif reward.is_due:
		state = State.REWARD
		talk.say_story(session().rounds(ACTIVITY))
		refresh_cursor()
	elif next == OPTIONS_SCREEN:
		_open_board()

func _on_reward_done() -> void:
	reward.complete(talk)
	state = State.WAITING
	refresh_cursor()

func _ask_for_board() -> void:
	if _can_cut():
		_end_speech()
		if state == State.TURNING:
			_after_turn = OPTIONS_SCREEN
	if state == State.WAITING:
		_open_board()

func _open_board() -> void:
	talk.clear()
	_pool.stop_all()
	module.cursors.show_cursor()
	module.show_screen(OPTIONS_SCREEN)

func _play_effect(field: String) -> void:
	_pool.play(str(_table[field]), TlcSoundChannel.Category.EFFECT, 0.0, false, EFFECT_PRIORITY)

func _leave() -> void:
	state = State.LEAVING
	talk.clear()
	_pool.stop_all()
	finish_leaving(false)
	module.cursors.hide_cursor()
	module.show_screen(PLACE_SCREEN)
