class_name Rr3EdWordsScreen
extends Rr3Screen

enum Phase { BUSY, PART, PHRASE, TYPING, LINE, FEEDBACK, PAGE, INTRO_LINE, PRAISE, LEAVING }
enum Request { NONE, PART, ROW, TYPED, CLOSE, DONE }

const PART_SPOT_PREFIX = "part"
const ROW_SPOT_PREFIX = "row"
const DONE_SPOT = "done"
const BACK_SPOT = "back"
const EFFECT_PRIORITY = 4

var phase: Phase = Phase.BUSY
var words: Rr3Words = null
var rules: Rr3EdWordsRules = null
var board: Rr3EdWordsBoard = null
var rabbit: Rr3EdWordsRabbit = null
var frame: Rr3ActivityFrame = null
var speaking = false
var line_pending = false
var _request: Request = Request.NONE
var _chosen = -1
var _choice_delay = 0
var _cut = false

func enter() -> void:
	stop_sound()
	words = module.words()
	stage.set_palette(Rr3Assets.ED_WORDS_PALETTE)
	board = Rr3EdWordsBoard.create(self)
	stage.stamp_layer.add_child(board)
	board.scroll_bar.value_changed.connect(board.scroll_line)
	rabbit = Rr3EdWordsRabbit.create(self)
	frame = Rr3ActivityFrame.create(module, Rr3Assets.Activity.ED_WORDS)
	add_widget(frame)
	rules = Rr3EdWordsRules.create(module.level(options_screen_name()), words, stage.random, module.ed_words_history)
	frame.set_level(rules.level)
	frame.show_tokens(module.session.round_count(module.session.active_profile, options_screen_name()))
	frame.show_meter(0)
	add_options_button()
	hotspots.add_rect(BACK_SPOT, Rr3Assets.ACTIVITY_BACK_RECT)
	start_script(_run)

func exit() -> void:
	stop_sound()
	board.release()

func options_screen_name() -> String:
	return Rr3Session.activity_name(Rr3Assets.Activity.ED_WORDS)

func options_button_rect() -> Rect2i:
	return Rr3Assets.ACTIVITY_OPTIONS_BUTTON_RECT

func play_effect(entry: int) -> void:
	stop_sound()
	sound_channel().play(module.bank_sound(Rr3Assets.ED_WORDS_BOARD_BANK, entry), EFFECT_PRIORITY, TlcSoundChannel.Category.EFFECT)

func was_cut() -> bool:
	return _cut

func play_lines(entries: Array, line_phase: Phase = Phase.LINE) -> bool:
	_cut = false
	phase = line_phase
	var cut = func(): return _cut
	for ii in range(0, entries.size(), 2):
		if not await sequence.wait_ticks_unless(entries[ii], cut):
			return false
		if _cut:
			break
		var clip: String = entries[ii + 1]
		stop_sound()
		speaking = true
		start_line(clip)
		var heard = await sequence.until(func(): return _cut or not sound_channel().is_playing_key(clip))
		speaking = false
		if not heard:
			return false
		if _cut:
			break
	return true

func await_request(waiting_phase: Phase) -> bool:
	_request = Request.NONE
	phase = waiting_phase
	return await sequence.until(func(): return _request != Request.NONE)

func on_tick() -> void:
	rabbit.tick()
	if board.field != null:
		board.field.tick()
	if phase == Phase.PAGE:
		board.scroll_bar.tick()

func can_toggle_options() -> bool:
	return super() and [Phase.PART, Phase.PHRASE, Phase.PAGE].has(phase)

func on_hotspot(spot_name: String) -> void:
	if phase == Phase.LEAVING:
		return
	if spot_name == BACK_SPOT:
		_leave()
	elif not [Phase.PART, Phase.PHRASE, Phase.PAGE].has(phase):
		return
	elif spot_name == OPTIONS_SPOT:
		module.open_options()
	elif spot_name == DONE_SPOT and phase == Phase.PAGE:
		_ask_for(Request.DONE)
	elif spot_name.begins_with(PART_SPOT_PREFIX) and phase == Phase.PART:
		var position_index = spot_name.trim_prefix(PART_SPOT_PREFIX).to_int()
		var delay = 0 if board.focused == position_index else Rr3Assets.ED_WORDS_PART_CLICK_TICKS
		rules.part_focus = position_index
		board.show_button_focus(position_index)
		_choose(Request.PART, position_index, delay)
	elif spot_name.begins_with(ROW_SPOT_PREFIX) and phase == Phase.PHRASE:
		var row = spot_name.trim_prefix(ROW_SPOT_PREFIX).to_int()
		rules.phrase_focus = row
		board.show_row_focus(row)
		_choose(Request.ROW, row)

func zone_at(point: Vector2i) -> String:
	if phase == Phase.PAGE and board.scroll_bar.covers(point):
		return "scroll_bar"
	if phase == Phase.FEEDBACK and Rr3Assets.ED_WORDS_CLOSE_RECTS.any(func(box): return box.has_point(point)):
		return "close"
	if phase == Phase.TYPING and Rr3Assets.ED_WORDS_ENTRY_CONFIRM_RECT.has_point(point):
		return "confirm"
	return super(point)

func on_pointer(event: InputEventMouse) -> bool:
	if phase == Phase.PAGE:
		return board.scroll_bar.handle_input(event)
	if not [Phase.LINE, Phase.INTRO_LINE, Phase.FEEDBACK, Phase.PRAISE, Phase.TYPING].has(phase):
		return false
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return true
	var point = Vector2i(event.position)
	if Rr3Assets.ACTIVITY_BACK_RECT.has_point(point):
		_leave()
	elif phase == Phase.LINE or phase == Phase.INTRO_LINE:
		_cut_lines()
	elif phase == Phase.FEEDBACK:
		if Rr3Assets.ED_WORDS_CLOSE_RECTS.any(func(box): return box.has_point(point)):
			_ask_for(Request.CLOSE)
	elif phase == Phase.TYPING and Rr3Assets.ED_WORDS_ENTRY_CONFIRM_RECT.has_point(point):
		board.field.handle_key(KEY_ENTER)
	return true

func on_key(keycode: Key) -> void:
	if phase == Phase.LEAVING:
		return
	if keycode == KEY_ESCAPE:
		_leave()
		return
	var is_enter = keycode == KEY_ENTER or keycode == KEY_KP_ENTER
	match phase:
		Phase.PART:
			if is_enter:
				_choose(Request.PART, rules.part_focus, Rr3Assets.ED_WORDS_PART_DELAY_TICKS)
			elif keycode == KEY_LEFT:
				board.show_button_focus(rules.move_part_focus(-1))
			elif keycode == KEY_RIGHT:
				board.show_button_focus(rules.move_part_focus(1))
		Phase.PHRASE:
			if is_enter:
				_choose(Request.ROW, rules.phrase_focus)
			elif keycode == KEY_UP:
				board.show_row_focus(rules.move_phrase_focus(-1))
			elif keycode == KEY_DOWN:
				board.show_row_focus(rules.move_phrase_focus(1))
		Phase.TYPING:
			board.field.handle_key(keycode)
		Phase.LINE:
			if is_enter:
				_cut_lines()
		Phase.INTRO_LINE:
			_cut_lines()
		Phase.FEEDBACK:
			if is_enter:
				_ask_for(Request.CLOSE)
		Phase.PAGE:
			if is_enter:
				_ask_for(Request.DONE)
			elif keycode == KEY_UP:
				board.scroll_line(board.scroll_bar.value - 1)
			elif keycode == KEY_DOWN:
				board.scroll_line(board.scroll_bar.value + 1)
			elif keycode == KEY_PAGEUP:
				board.scroll_line(board.scroll_bar.value - Rr3Assets.ED_WORDS_SCROLL_PAGE)
			elif keycode == KEY_PAGEDOWN:
				board.scroll_line(board.scroll_bar.value + Rr3Assets.ED_WORDS_SCROLL_PAGE)

func on_character(character: String) -> void:
	if phase == Phase.TYPING:
		board.field.handle_character(character)

func _cut_lines() -> void:
	_cut = true
	stop_sound()

func _ask_for(next_request: Request) -> void:
	_request = next_request
	phase = Phase.BUSY

func _choose(next_request: Request, choice: int, delay_ticks: int = 0) -> void:
	_chosen = choice
	_choice_delay = delay_ticks
	_ask_for(next_request)

func _leave() -> void:
	phase = Phase.LEAVING
	sequence.cancel()
	stop_sound()
	board.close_field()
	module.show_main_menu()

func _run() -> void:
	while not Rr3EdWordsRules.deadline_due(stored_rounds()):
		if not await _run_story():
			return
	_start_deadline()

func stored_rounds() -> int:
	return module.session.round_count(module.session.active_profile, options_screen_name())

func _start_deadline() -> void:
	phase = Phase.LEAVING
	stop_sound()
	var session = module.session
	var profile_name = session.active_profile
	session.set_level(profile_name, options_screen_name(), Rr3EdWordsRules.next_level(rules.level))
	session.set_round_count(profile_name, options_screen_name(), 0)
	session.save()
	module.show_ed_words_deadline(rules.level)

func _finish_story() -> bool:
	phase = Phase.BUSY
	var session = module.session
	var profile_name = session.active_profile
	var activity = options_screen_name()
	var rounds = stored_rounds() + 1
	session.set_finished(profile_name, activity, true)
	session.set_story(profile_name, activity, {"text": rules.plain_story()})
	session.set_round_count(profile_name, activity, rounds)
	session.save()
	var award = Rr3ActivityAward.create(self, frame, Rr3Assets.ED_WORDS_BOARD_BANK, board.play_sheet)
	if not await award.run(rounds):
		return false
	if module.show_second_instruction(Rr3DialogRules.SecondInstruction.STORY):
		if not await sequence.until(is_top_screen):
			return false
	return await rabbit.praise(rules.praise_pose(), rules.praise_word())

func _run_story() -> bool:
	phase = Phase.BUSY
	frame.show_meter(0)
	if module.show_level_instruction(options_screen_name()):
		if not await sequence.until(is_top_screen):
			return false
	if not rules.new_story():
		_leave()
		return false
	while rules.next_sentence():
		if not await _run_sentence():
			return false
	if not await _run_page():
		return false
	if not rules.story_earned():
		return true
	return await _finish_story()

func _run_sentence() -> bool:
	phase = Phase.BUSY
	board.show_story(rules.story_segments(), true)
	if line_pending:
		line_pending = false
		if module.session.voice_enabled():
			var clip = Rr3Assets.ed_words_voice(module.take_ed_words_intro_line())
			if not await play_lines([0, clip], Phase.INTRO_LINE):
				return false
			phase = Phase.BUSY
	_add_spots(PART_SPOT_PREFIX, Rr3Assets.ED_WORDS_PART_BUTTON_RECTS)
	while rules.phase == Rr3EdWordsRules.Phase.PART:
		if not await _try_part():
			return false
	return await _run_phrase()

func _show_progress(prompt_index: int) -> void:
	if rules.points > 0:
		frame.show_meter(rules.points)
	else:
		frame.show_prompt(prompt_index)

func _try_part() -> bool:
	board.show_parts(rules.choices)
	_show_progress(Rr3Assets.ED_WORDS_PROMPT_PART)
	if not await await_request(Phase.PART):
		return false
	play_effect(Rr3Assets.ED_WORDS_EFFECT_CHOSEN)
	if not await sequence.wait_ticks(_choice_delay):
		return false
	var outcome = rules.choose_part(_chosen)
	if outcome == Rr3EdWordsRules.Outcome.CORRECT:
		return true
	var revealed = outcome == Rr3EdWordsRules.Outcome.REVEALED
	var entries = Rr3Assets.ed_words_feedback_voices(rules.last_feedback, rules.feedback_part)
	var prompt_index = Rr3Assets.ED_WORDS_PROMPT_CLOSE if revealed else Rr3Assets.ED_WORDS_PROMPT_FEEDBACK
	return await rabbit.feedback(feedback_text(), entries, prompt_index)

func feedback_text() -> String:
	var template = words.ui_string(Rr3Assets.ED_WORDS_FEEDBACK_STRINGS[rules.last_feedback])
	return template.replace("%s", _part_label(rules.feedback_part))

func _part_label(part: int) -> String:
	return words.sentence_part_label(Rr3Assets.ED_WORDS_PART_KEYS[part])

func _run_phrase() -> bool:
	_clear_spots()
	var rows = rules.phrase_options()
	rows.append(words.ui_string(Rr3Assets.ED_WORDS_TYPE_OWN_STRING).replace("%s", _part_label(rules.correct_part())))
	board.show_phrases(words.ed_words_box_label(rules.correct_part()), rows)
	board.show_row_focus(rules.phrase_focus)
	_add_spots(ROW_SPOT_PREFIX, Rr3Assets.ED_WORDS_PHRASE_ROW_RECTS)
	_show_progress(Rr3Assets.ED_WORDS_PROMPT_PHRASE)
	if not await await_request(Phase.PHRASE):
		return false
	play_effect(Rr3Assets.ED_WORDS_EFFECT_CHOSEN)
	_clear_spots()
	if _chosen == Rr3EdWordsRules.TYPED_ROW:
		if not await _run_typing():
			return false
	else:
		rules.choose_phrase(_chosen)
	var earned = rules.earned_points()
	for ii in earned:
		play_effect(Rr3Assets.ED_WORDS_EFFECT_POINT)
		frame.show_meter(rules.points - earned + ii + 1)
		if not await sequence.wait_ms(Rr3Assets.ACTIVITY_POINT_MILLISECONDS):
			return false
	return earned == 0 or await sequence.wait_ms(Rr3Assets.ED_WORDS_AFTER_POINTS_MILLISECONDS)

func _run_typing() -> bool:
	var field = board.open_field(Rr3EdWordsRules.TYPED_ROW)
	field.key_accepted.connect(play_effect.bind(Rr3Assets.ED_WORDS_EFFECT_KEY))
	field.submitted.connect(func(_value): _ask_for(Request.TYPED))
	field.open_keyboard(module.host)
	frame.show_prompt(Rr3Assets.ED_WORDS_PROMPT_TYPING)
	if not await await_request(Phase.TYPING):
		return false
	board.close_field()
	rules.type_phrase(field.text)
	frame.show_meter(rules.points - rules.earned_points())
	return true

func _run_page() -> bool:
	phase = Phase.BUSY
	_show_progress(Rr3Assets.ED_WORDS_PROMPT_CLOSE)
	board.show_page(rules.story_segments())
	hotspots.add_rect(DONE_SPOT, Rr3Assets.ED_WORDS_DONE_RECT)
	if not await await_request(Phase.PAGE):
		return false
	play_effect(Rr3Assets.ED_WORDS_EFFECT_DONE)
	board.press_done()
	if not await sequence.wait_ticks(Rr3Assets.ED_WORDS_DONE_TICKS):
		return false
	hotspots.remove(DONE_SPOT)
	board.hide_scroll_bar()
	board.clear_panel()
	return true

func _add_spots(prefix: String, rects: Array) -> void:
	for ii in rects.size():
		hotspots.add_rect(prefix + str(ii), rects[ii])

func _clear_spots() -> void:
	for ii in Rr3EdWordsRules.CHOICE_COUNT:
		hotspots.remove(PART_SPOT_PREFIX + str(ii))
		hotspots.remove(ROW_SPOT_PREFIX + str(ii))
