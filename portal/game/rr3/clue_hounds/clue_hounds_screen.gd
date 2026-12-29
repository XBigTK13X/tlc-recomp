class_name Rr3ClueHoundsScreen
extends Rr3Screen

enum Phase { ENTERING, BUSY, LINE, WAITING, FEEDBACK, LEAVING }
enum Request { NONE, SUBMIT, SIGN, CLOSE }

const WORD_SPOT_PREFIX = "word"
const DONE_SPOT = "done"
const SPEAKER_SPOT = "speaker"
const SIGN_SPOT = "sign"
const BACK_SPOT = "back"
const EFFECT_PRIORITY = 4

var restarted = false
var phase: Phase = Phase.ENTERING
var words: Rr3Words = null
var rules: Rr3ClueHoundsRules = null
var board: Rr3ClueHoundsBoard = null
var hosts: Rr3ClueHoundsHosts = null
var frame: Rr3ActivityFrame = null
var voices: Rr3VoiceList = null
var focus = 0
var focus_shown = false
var reading_clip = ""
var stories_started = 0
var mystery: Rr3ClueHoundsMystery = null
var _reading_queue: Array[String] = []
var _reading_gap = 0
var _request: Request = Request.NONE
var _word_spots = 0
var _answering = false

func enter() -> void:
	stop_sound()
	words = module.words()
	voices = Rr3VoiceList.create(self)
	stage.set_palette(Rr3Assets.CLUE_HOUNDS_PALETTE)
	board = Rr3ClueHoundsBoard.create(self)
	hosts = Rr3ClueHoundsHosts.create(self)
	mystery = Rr3ClueHoundsMystery.create(self)
	frame = Rr3ActivityFrame.create(module, Rr3Assets.Activity.CLUE_HOUNDS)
	add_widget(frame)
	stage.text_layer.move_child(frame, board.overlay.get_index())
	rules = Rr3ClueHoundsRules.create(module.level(options_screen_name()), words, stage.random, module.clue_history)
	frame.set_level(rules.level)
	frame.show_tokens(module.session.round_count(module.session.active_profile, options_screen_name()))
	add_options_button()
	hotspots.add_rect(BACK_SPOT, Rr3Assets.ACTIVITY_BACK_RECT)
	start_script(_run)

func exit() -> void:
	stop_sound()
	board.release()

func options_screen_name() -> String:
	return Rr3Session.activity_name(Rr3Assets.Activity.CLUE_HOUNDS)

func options_button_rect() -> Rect2i:
	return Rr3Assets.ACTIVITY_OPTIONS_BUTTON_RECT

func sentence_voice() -> String:
	return Rr3Assets.clue_sentence_voice(rules.level, rules.story_index, rules.sentence_index)

func find_text() -> String:
	var template = words.ui_string(Rr3Assets.CLUE_HOUNDS_FIND_STRING)
	return template.replace("%s", words.clue_part_label(_target_part()))

func play_effect(entry: int) -> void:
	stop_sound()
	sound_channel().play(module.bank_sound(Rr3Assets.CLUE_HOUNDS_BOARD_BANK, entry), EFFECT_PRIORITY, TlcSoundChannel.Category.EFFECT)

func read_clips(clips: Array[String]) -> void:
	stop_sound()
	_reading_queue.assign(clips)
	_reading_gap = 0
	reading_clip = _reading_queue.pop_front()
	board.press_button(Rr3Assets.CLUE_HOUNDS_SPEAKER_BUTTON, true)
	start_line(reading_clip)

func clear_sentence_spots() -> void:
	_answering = false
	for ii in _word_spots:
		hotspots.remove(WORD_SPOT_PREFIX + str(ii))
	_word_spots = 0
	hotspots.remove(DONE_SPOT)
	hotspots.remove(SPEAKER_SPOT)

func on_tick() -> void:
	voices.tick()
	board.tick()
	_continue_reading()
	_sync_speaker()

func can_toggle_options() -> bool:
	return super() and phase == Phase.WAITING

func on_hotspot(spot_name: String) -> void:
	if phase == Phase.LEAVING:
		return
	if spot_name == BACK_SPOT:
		_leave()
		return
	if phase != Phase.WAITING:
		return
	_stop_reading()
	if spot_name == OPTIONS_SPOT:
		module.open_options()
	elif mystery.is_open():
		mystery.on_hotspot(spot_name)
	elif spot_name == DONE_SPOT:
		_submit()
	elif spot_name == SPEAKER_SPOT:
		_read_sentence()
	elif spot_name == SIGN_SPOT:
		if not module.session.voice_enabled():
			return
		_request = Request.SIGN
		phase = Phase.BUSY
	else:
		var word = spot_name.trim_prefix(WORD_SPOT_PREFIX).to_int()
		for ii in focus_item_count():
			if _focus_words(ii).has(word):
				focus = ii
		_toggle(word)
		_show_focus()

func zone_at(point: Vector2i) -> String:
	if phase == Phase.FEEDBACK and Rr3Assets.CLUE_HOUNDS_FEEDBACK_CLOSE_RECTS.any(func(box): return box.has_point(point)):
		return "close"
	return super(point)

func on_pointer(event: InputEventMouse) -> bool:
	if phase != Phase.FEEDBACK:
		return false
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var point = Vector2i(event.position)
		if Rr3Assets.ACTIVITY_BACK_RECT.has_point(point):
			_leave()
		elif Rr3Assets.CLUE_HOUNDS_FEEDBACK_CLOSE_RECTS.any(func(box): return box.has_point(point)):
			_close_feedback()
	return true

func on_key(keycode: Key) -> void:
	if phase == Phase.LEAVING:
		return
	if keycode == KEY_ESCAPE:
		_leave()
		return
	var is_enter = keycode == KEY_ENTER or keycode == KEY_KP_ENTER
	if phase == Phase.LINE and (is_enter or keycode == KEY_SPACE):
		hosts.skip()
	elif phase == Phase.FEEDBACK and is_enter:
		_close_feedback()
	elif phase == Phase.WAITING:
		_stop_reading()
		if mystery.is_open():
			mystery.on_key(keycode)
		elif is_enter:
			_activate_focus()
		elif keycode == KEY_LEFT:
			_move_focus(-1)
		elif keycode == KEY_RIGHT:
			_move_focus(1)

func focus_item_count() -> int:
	return rules.sentence.group_count() if Rr3ClueHoundsRules.selects_phrases(rules.level) else rules.sentence.words.size()

func _focus_words(item: int) -> Array[int]:
	if Rr3ClueHoundsRules.selects_phrases(rules.level):
		return rules.sentence.group_words(item)
	var single: Array[int] = [item]
	return single

func _leave() -> void:
	phase = Phase.LEAVING
	sequence.cancel()
	reading_clip = ""
	_reading_queue.clear()
	stop_sound()
	module.show_main_menu()

func _submit() -> void:
	phase = Phase.BUSY
	_request = Request.SUBMIT

func _close_feedback() -> void:
	phase = Phase.BUSY
	_request = Request.CLOSE

func await_close() -> bool:
	_request = Request.NONE
	phase = Phase.FEEDBACK
	return await sequence.until(func(): return _request == Request.CLOSE)

func stop_answering() -> void:
	_answering = false

func _toggle(word: int) -> void:
	if not rules.toggle(word):
		return
	play_effect(Rr3Assets.CLUE_HOUNDS_TOGGLE_EFFECT)
	board.story_text.mark(rules.selected)

func _read_sentence() -> void:
	if not module.session.voice_enabled():
		return
	var clips: Array[String] = [sentence_voice()]
	read_clips(clips)

func _continue_reading() -> void:
	if reading_clip == "" or sound_channel().is_playing_key(reading_clip):
		return
	if _reading_queue.is_empty():
		_stop_reading()
		return
	_reading_gap += 1
	if _reading_gap >= Rr3Assets.CLUE_HOUNDS_REREAD_GAP_TICKS:
		_reading_gap = 0
		reading_clip = _reading_queue.pop_front()
		start_line(reading_clip)

func _stop_reading() -> void:
	if reading_clip == "":
		return
	var clip = reading_clip
	reading_clip = ""
	_reading_queue.clear()
	if sound_channel().is_playing_key(clip):
		stop_sound()
	if mystery.is_open():
		mystery.show_focus()
	else:
		_show_focus()

func _move_focus(offset: int) -> void:
	var count = focus_item_count() + 1
	if board.is_button_shown(Rr3Assets.CLUE_HOUNDS_SPEAKER_BUTTON):
		count += 1
	focus = posmod(focus + offset, count)
	focus_shown = true
	_show_focus()

func _activate_focus() -> void:
	var items = focus_item_count()
	if focus < items:
		_toggle(_focus_words(focus)[0])
	elif focus == items:
		_submit()
	else:
		_read_sentence()

func _show_focus() -> void:
	if rules.sentence == null:
		return
	var items = focus_item_count()
	var none: Array[int] = []
	board.story_text.underline(_focus_words(focus) if focus_shown and focus < items else none)
	board.press_button(Rr3Assets.CLUE_HOUNDS_DONE_BUTTON, focus_shown and focus == items)
	board.press_button(Rr3Assets.CLUE_HOUNDS_SPEAKER_BUTTON, reading_clip != "" or (focus_shown and focus == items + 1))

func _sync_speaker() -> void:
	if not _answering and not mystery.is_open():
		return
	var wanted = module.session.voice_enabled()
	var button = Rr3Assets.CLUE_HOUNDS_SPEAKER_BUTTON
	if wanted == board.is_button_shown(button):
		return
	if wanted:
		board.appear_button(button)
		hotspots.add_rect(SPEAKER_SPOT, Rr3Assets.CLUE_HOUNDS_BUTTON_RECTS[button])
	else:
		_stop_reading()
		board.leave_button(button)
		hotspots.remove(SPEAKER_SPOT)
		if not mystery.is_open() and focus > focus_item_count():
			focus = 0
			_show_focus()

func _run() -> void:
	while not Rr3ClueHoundsRules.deadline_due(stored_rounds()):
		if not await _run_story():
			return
		if not await _finish_story():
			return
	_start_deadline()

func stored_rounds() -> int:
	return module.session.round_count(module.session.active_profile, options_screen_name())

func _start_deadline() -> void:
	phase = Phase.LEAVING
	stop_sound()
	var session = module.session
	var profile_name = session.active_profile
	session.set_level(profile_name, options_screen_name(), Rr3ClueHoundsRules.next_level(rules.level))
	session.set_round_count(profile_name, options_screen_name(), 0)
	session.save()
	module.show_clue_deadline(rules.level)

func _run_story() -> bool:
	phase = Phase.BUSY
	frame.show_meter(0)
	if not rules.new_story():
		_leave()
		return false
	if module.show_level_instruction(options_screen_name()):
		if not await sequence.until(is_top_screen):
			return false
	if not await _open_story():
		return false
	while rules.next_sentence() != null:
		if not await _run_sentence():
			return false
	return true

func _open_story() -> bool:
	_answering = false
	stories_started += 1
	if stories_started > 1:
		board.clear_paper()
		play_effect(Rr3Assets.CLUE_HOUNDS_CARD_EFFECT)
		for ii in Rr3Assets.CLUE_HOUNDS_CARD_RISE_TICKS:
			board.show_card(ii + 1)
			if not await sequence.wait_ticks(1):
				return false
		if not await sequence.wait_ticks(Rr3Assets.CLUE_HOUNDS_CARD_WAIT_TICKS):
			return false
	var animation = board.play_sheet(Rr3Assets.CLUE_HOUNDS_NEW_STORY, Rr3Assets.SheetTrack.FIRST, Rr3Assets.CLUE_HOUNDS_NEW_STORY_SOUND_BASE)
	if not await sequence.until_finished(animation):
		return false
	release_actor(animation)
	return true

func _finish_story() -> bool:
	phase = Phase.BUSY
	if rules.story_earned():
		clear_sentence_spots()
		return await mystery.run_earned()
	if module.show_second_instruction(Rr3DialogRules.SecondInstruction.MYSTERY):
		return await sequence.until(is_top_screen)
	return true

func _run_sentence() -> bool:
	phase = Phase.BUSY
	_show_sentence()
	if not await hosts.ask(Rr3Assets.clue_find_voice(_target_part()), find_text()):
		return false
	hotspots.add_rect(SIGN_SPOT, Rr3Assets.CLUE_HOUNDS_SIGN_REGION)
	_show_standing_prompt()
	while true:
		if not await _wait_for_request():
			return false
		if _request == Request.SIGN:
			if not await hosts.say(Rr3Assets.clue_find_voice(_target_part())):
				return false
			continue
		play_effect(Rr3Assets.CLUE_HOUNDS_PRESS_EFFECT)
		var outcome = rules.submit()
		if outcome == Rr3ClueHoundsRules.Outcome.CORRECT:
			return await Rr3ClueHoundsOutcomes.reward(self)
		if not await Rr3ClueHoundsOutcomes.explain(self, outcome):
			return false
		if outcome == Rr3ClueHoundsRules.Outcome.REVEALED or rules.try_index >= Rr3ClueHoundsRules.TRY_LIMIT:
			hotspots.remove(SIGN_SPOT)
			board.clear_sign()
			return true
		_show_standing_prompt()
	return false

func _show_sentence() -> void:
	focus = 0
	focus_shown = false
	for ii in _word_spots:
		hotspots.remove(WORD_SPOT_PREFIX + str(ii))
	if not module.session.voice_enabled():
		play_effect(Rr3Assets.CLUE_HOUNDS_SENTENCE_EFFECT)
	board.show_sentence(rules.sentence)
	_word_spots = board.story_text.regions.size()
	for ii in _word_spots:
		hotspots.add_rect(WORD_SPOT_PREFIX + str(ii), board.story_text.regions[ii])
	board.hide_buttons()
	board.show_button(Rr3Assets.CLUE_HOUNDS_DONE_BUTTON)
	hotspots.add_rect(DONE_SPOT, Rr3Assets.CLUE_HOUNDS_BUTTON_RECTS[Rr3Assets.CLUE_HOUNDS_DONE_BUTTON])
	hotspots.remove(SPEAKER_SPOT)
	if module.session.voice_enabled():
		board.show_button(Rr3Assets.CLUE_HOUNDS_SPEAKER_BUTTON)
		hotspots.add_rect(SPEAKER_SPOT, Rr3Assets.CLUE_HOUNDS_BUTTON_RECTS[Rr3Assets.CLUE_HOUNDS_SPEAKER_BUTTON])
	_answering = true

func _wait_for_request() -> bool:
	_request = Request.NONE
	focus = 0
	focus_shown = false
	_show_focus()
	phase = Phase.WAITING
	if not await sequence.until(func(): return _request != Request.NONE):
		return false
	focus_shown = false
	_show_focus()
	return true

func _show_standing_prompt() -> void:
	if rules.points > 0:
		frame.show_meter(rules.points)
	elif Rr3ClueHoundsRules.selects_phrases(rules.level):
		frame.show_prompt(Rr3Assets.CLUE_HOUNDS_PROMPT_FIND_PHRASE)
	else:
		frame.show_prompt(Rr3Assets.CLUE_HOUNDS_PROMPT_FIND_WORDS)

func _target_part() -> int:
	return rules.sentence.group_parts[rules.target_group]
