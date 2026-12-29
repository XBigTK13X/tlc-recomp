class_name Rr3SneakPeekScreen
extends Rr3Screen

enum Phase { ENTERING, BUSY, LINE, READING, WAITING, FEEDBACK, MENU, CARTOON, LEAVING }
enum Request { NONE, CHOOSE, REPLAY, CLOSE, CARTOON, DONE }

const CHOICE_SPOT_PREFIX = "choice"
const PLATE_SPOT = "plate"
const BACK_SPOT = "back"
const EFFECT_PRIORITY = 4

var restarted = false
var phase: Phase = Phase.ENTERING
var words: Rr3Words = null
var rules: Rr3SneakPeekRules = null
var board: Rr3SneakPeekBoard = null
var hosts: Rr3SneakPeekHosts = null
var frame: Rr3ActivityFrame = null
var cartoon: Rr3SneakPeekCartoon = null
var stories_started = 0
var _request: Request = Request.NONE
var _chosen = -1
var _intro_pending = true
var _cut = false
var _click_cuts = false

func enter() -> void:
	stop_sound()
	words = module.words()
	_intro_pending = not restarted
	stage.set_palette(Rr3Assets.SNEAK_PEEK_PALETTE)
	board = Rr3SneakPeekBoard.create(self)
	stage.stamp_layer.add_child(board)
	hosts = Rr3SneakPeekHosts.create(self)
	cartoon = Rr3SneakPeekCartoon.create(self)
	frame = Rr3ActivityFrame.create(module, Rr3Assets.Activity.SNEAK_PEEK)
	add_widget(frame)
	rules = Rr3SneakPeekRules.create(module.level(options_screen_name()), words, stage.random, module.peek_history)
	frame.set_level(rules.level)
	frame.show_tokens(module.session.round_count(module.session.active_profile, options_screen_name()))
	frame.show_meter(0)
	add_options_button()
	hotspots.add_rect(BACK_SPOT, Rr3Assets.ACTIVITY_BACK_RECT)
	start_script(_run)

func exit() -> void:
	stop_sound()
	cartoon.effects.stop_all()
	board.release()

func options_screen_name() -> String:
	return Rr3Session.activity_name(Rr3Assets.Activity.SNEAK_PEEK)

func options_button_rect() -> Rect2i:
	return Rr3Assets.ACTIVITY_OPTIONS_BUTTON_RECT

func play_effect(entry: int) -> void:
	stop_sound()
	sound_channel().play(module.bank_sound(Rr3Assets.SNEAK_PEEK_BOARD_BANK, entry), EFFECT_PRIORITY, TlcSoundChannel.Category.EFFECT)

func was_cut() -> bool:
	return _cut

func play_lines(entries: Array, line_phase: Phase, click_cuts: bool) -> bool:
	_cut = false
	_click_cuts = click_cuts
	phase = line_phase
	stop_sound()
	var cut = func(): return _cut
	for ii in range(0, entries.size(), 2):
		if not await sequence.wait_ticks_unless(entries[ii], cut):
			return false
		if _cut:
			break
		var clip: String = entries[ii + 1]
		start_line(clip)
		if not await sequence.until(func(): return _cut or not sound_channel().is_playing_key(clip)):
			return false
		if _cut:
			break
	phase = Phase.BUSY
	return true

func question_text() -> String:
	if rules.question_kind() == Rr3SneakPeekRules.Kind.ENDING:
		return words.ui_string(Rr3Assets.SNEAK_PEEK_FINISH_STRING)
	return words.ui_string(Rr3Assets.SNEAK_PEEK_FIND_STRING).replace("%s", words.peek_order_text(rules.order_parts()))

func feedback_text() -> String:
	var template = words.ui_string(Rr3Assets.SNEAK_PEEK_FEEDBACK_STRINGS[rules.last_feedback])
	return template.replace("%s", words.peek_order_text(rules.feedback_parts))

func on_tick() -> void:
	hosts.tick()
	if phase == Phase.MENU:
		cartoon.sync_speaker()

func can_toggle_options() -> bool:
	return super() and (phase == Phase.WAITING or phase == Phase.MENU)

func on_hotspot(spot_name: String) -> void:
	if phase == Phase.LEAVING:
		return
	if spot_name == BACK_SPOT:
		_leave()
	elif phase != Phase.WAITING and phase != Phase.MENU:
		return
	elif spot_name == OPTIONS_SPOT:
		module.open_options()
	elif spot_name.begins_with(Rr3SneakPeekCartoon.SPOT_PREFIX):
		cartoon.press(spot_name.trim_prefix(Rr3SneakPeekCartoon.SPOT_PREFIX).to_int())
	elif spot_name == PLATE_SPOT:
		ask_for(Request.REPLAY)
	elif spot_name.begins_with(CHOICE_SPOT_PREFIX):
		_choose(spot_name.trim_prefix(CHOICE_SPOT_PREFIX).to_int())

func zone_at(point: Vector2i) -> String:
	if phase == Phase.FEEDBACK and Rr3Assets.SNEAK_PEEK_FEEDBACK_CLOSE_RECTS.any(func(box): return box.has_point(point)):
		return "close"
	return super(point)

func on_pointer(event: InputEventMouse) -> bool:
	if not [Phase.LINE, Phase.READING, Phase.FEEDBACK].has(phase):
		return false
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return true
	var point = Vector2i(event.position)
	if phase == Phase.READING:
		_cut_lines()
	elif Rr3Assets.ACTIVITY_BACK_RECT.has_point(point):
		_leave()
	elif phase == Phase.LINE:
		if _click_cuts:
			_cut_lines()
	elif Rr3Assets.SNEAK_PEEK_FEEDBACK_CLOSE_RECTS.any(func(box): return box.has_point(point)):
		ask_for(Request.CLOSE)
	return true

func on_key(keycode: Key) -> void:
	if phase == Phase.LEAVING:
		return
	if keycode == KEY_ESCAPE:
		_leave()
		return
	var is_enter = keycode == KEY_ENTER or keycode == KEY_KP_ENTER
	if phase == Phase.READING:
		_cut_lines()
	elif phase == Phase.LINE and (is_enter or keycode == KEY_SPACE):
		_cut_lines()
	elif phase == Phase.FEEDBACK and is_enter:
		ask_for(Request.CLOSE)
	elif phase == Phase.MENU:
		cartoon.on_key(keycode)
	elif phase == Phase.WAITING:
		if is_enter:
			_choose(rules.focus)
		elif keycode == KEY_UP:
			board.show_focus(rules.move_focus(-1))
		elif keycode == KEY_DOWN:
			board.show_focus(rules.move_focus(1))

func _cut_lines() -> void:
	_cut = true
	stop_sound()

func request() -> Request:
	return _request

func ask_for(next_request: Request) -> void:
	_request = next_request
	phase = Phase.BUSY

func _choose(position_index: int) -> void:
	_chosen = position_index
	ask_for(Request.CHOOSE)

func _leave() -> void:
	phase = Phase.LEAVING
	sequence.cancel()
	stop_sound()
	cartoon.effects.stop_all()
	module.show_main_menu()

func await_request(waiting_phase: Phase) -> bool:
	_request = Request.NONE
	phase = waiting_phase
	return await sequence.until(func(): return _request != Request.NONE)

func _run() -> void:
	while not Rr3SneakPeekRules.deadline_due(stored_rounds()):
		if not await _run_story():
			return
	await _start_deadline()

func stored_rounds() -> int:
	return module.session.round_count(module.session.active_profile, options_screen_name())

func _start_deadline() -> void:
	phase = Phase.BUSY
	if not await sequence.wait_ticks(Rr3Assets.SNEAK_PEEK_CHOICE_DELAY_TICKS):
		return
	phase = Phase.LEAVING
	stop_sound()
	var session = module.session
	var profile_name = session.active_profile
	session.set_level(profile_name, options_screen_name(), Rr3SneakPeekRules.next_level(rules.level))
	session.set_round_count(profile_name, options_screen_name(), 0)
	session.save()
	module.show_peek_deadline(rules.level)

func _finish_story() -> bool:
	phase = Phase.BUSY
	var session = module.session
	var profile_name = session.active_profile
	var activity = options_screen_name()
	var rounds = stored_rounds() + 1
	session.set_finished(profile_name, activity, true)
	session.set_story(profile_name, activity, {"text_id": rules.story.text_id})
	session.set_round_count(profile_name, activity, rounds)
	session.save()
	_clear_spots()
	board.clear_plate()
	var award = Rr3ActivityAward.create(self, frame, Rr3Assets.SNEAK_PEEK_BOARD_BANK, board.play_sheet)
	if not await award.run(rounds):
		return false
	if module.show_second_instruction(Rr3DialogRules.SecondInstruction.STORY):
		if not await sequence.until(is_top_screen):
			return false
	return await cartoon.run()

func _run_story() -> bool:
	phase = Phase.BUSY
	frame.show_meter(0)
	if module.show_level_instruction(options_screen_name()):
		if not await sequence.until(is_top_screen):
			return false
	if stories_started > 0 and not await _show_new_story_card():
		return false
	stories_started += 1
	if not rules.new_story():
		_leave()
		return false
	while rules.next_question():
		if not await _run_question():
			return false
	if rules.story_earned():
		return await _finish_story()
	if module.show_second_instruction(Rr3DialogRules.SecondInstruction.CARTOON):
		return await sequence.until(is_top_screen)
	return true

func _show_new_story_card() -> bool:
	_clear_spots()
	board.clear_story()
	board.clear_plate()
	play_effect(Rr3Assets.SNEAK_PEEK_EFFECT_CARD)
	for ii in Rr3Assets.SNEAK_PEEK_CARD_RISE_TICKS:
		board.show_card(ii + 1)
		if not await sequence.wait_ticks(1):
			return false
	if not await sequence.wait_ticks(Rr3Assets.SNEAK_PEEK_CARD_WAIT_TICKS):
		return false
	board.hide_card()
	return true

func _run_question() -> bool:
	phase = Phase.BUSY
	board.show_choices(rules.choices, rules.focus)
	_add_spots()
	var with_intro = _intro_pending and rules.question_kind() == Rr3SneakPeekRules.Kind.ORDER
	_intro_pending = false
	var entries = Rr3Assets.peek_prompt_voices(rules.question_kind(), rules.order_parts(), with_intro)
	if not module.session.voice_enabled():
		play_effect(Rr3Assets.SNEAK_PEEK_EFFECT_QUESTION)
	while true:
		if rules.points > 0:
			frame.show_meter(rules.points)
		else:
			frame.show_prompt(Rr3Assets.SNEAK_PEEK_PROMPT_CHOOSE)
		board.show_plate(question_text())
		if module.session.voice_enabled() and not await hosts.ask(entries):
			return false
		if not await _await_choice(entries):
			return false
		play_effect(Rr3Assets.SNEAK_PEEK_EFFECT_CHOSEN)
		var outcome = rules.choose(_chosen)
		board.show_focus(rules.focus)
		if not await sequence.until_sound_idle():
			return false
		if outcome == Rr3SneakPeekRules.Outcome.CORRECT:
			return await _reward()
		if hosts.left_standing and not await hosts.leave_left():
			return false
		if not await sequence.wait_ticks(Rr3Assets.SNEAK_PEEK_CHOICE_DELAY_TICKS):
			return false
		if not await _explain(outcome):
			return false
		if outcome == Rr3SneakPeekRules.Outcome.REVEALED:
			return true
	return false

func _await_choice(entries: Array) -> bool:
	while true:
		if not await await_request(Phase.WAITING):
			return false
		if _request == Request.CHOOSE:
			return true
		if module.session.voice_enabled() and not await play_lines(entries, Phase.READING, true):
			return false
	return false

func _reward() -> bool:
	if module.session.voice_enabled():
		var clip = Rr3Assets.peek_sentence_voice(rules.level, rules.story_index, rules.question_index)
		if not await play_lines([0, clip], Phase.READING, true):
			return false
	if hosts.left_standing and not await hosts.leave_left():
		return false
	if not await sequence.wait_ticks(Rr3Assets.SNEAK_PEEK_CHOICE_DELAY_TICKS):
		return false
	board.clear_plate()
	var earned = rules.earned_points()
	for ii in earned:
		stop_sound()
		sound_channel().play(module.bank_sound(Rr3Assets.SNEAK_PEEK_BOARD_BANK, Rr3Assets.ACTIVITY_POINT_BANK_INDEX), EFFECT_PRIORITY, TlcSoundChannel.Category.EFFECT)
		frame.show_meter(rules.points - earned + ii + 1)
		if not await sequence.wait_ms(Rr3Assets.ACTIVITY_POINT_MILLISECONDS):
			return false
	return true

func _explain(outcome: Rr3SneakPeekRules.Outcome) -> bool:
	board.clear_plate()
	if module.session.voice_enabled():
		if not await hosts.appear_right():
			return false
	else:
		play_effect(Rr3Assets.SNEAK_PEEK_EFFECT_FEEDBACK)
	var revealed = outcome == Rr3SneakPeekRules.Outcome.REVEALED
	if revealed:
		board.show_reveal(rules.correct_position)
	board.show_bubble(feedback_text())
	frame.show_prompt(Rr3Assets.ACTIVITY_PROMPT_GO_ON if revealed else Rr3Assets.ACTIVITY_PROMPT_TRY_AGAIN)
	if module.session.voice_enabled() and not await hosts.answer(Rr3Assets.peek_feedback_voices(rules.last_feedback, rules.feedback_parts)):
		return false
	if not await await_request(Phase.FEEDBACK):
		return false
	board.clear_bubble()
	if hosts.right_standing and not await hosts.leave_right():
		return false
	return true

func _add_spots() -> void:
	_clear_spots()
	for ii in board.choice_regions.size():
		hotspots.add_rect(CHOICE_SPOT_PREFIX + str(ii), board.choice_regions[ii])
	hotspots.add_rect(PLATE_SPOT, Rr3Assets.SNEAK_PEEK_PLATE_RECT)

func _clear_spots() -> void:
	for ii in Rr3SneakPeekRules.CHOICE_COUNT:
		hotspots.remove(CHOICE_SPOT_PREFIX + str(ii))
	hotspots.remove(PLATE_SPOT)
