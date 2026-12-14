extends "res://testing/suites/rr3_exit_route_support.gd"

const ClueSynthetic = preload("res://testing/suites/rr3_clue_hounds_synthetic.gd")
const PeekSynthetic = preload("res://testing/suites/rr3_sneak_peek_synthetic.gd")
const EdSynthetic = preload("res://testing/suites/rr3_ed_words_synthetic.gd")

func _scoop_phase(phase: Rr3ScoopScreen.Phase) -> bool:
	return _step_until(func(): return _screen().phase == phase)

func _enter_scoop_movie(state: String) -> bool:
	if state == "scoop_deadline":
		if not _show(module.show_scoop_deadline.bind(MARKER_LEVEL - 1)):
			return false
	elif not _show(module.show_activity.bind(MARKER_ACTIVITY)):
		return false
	var movies = _screen() as Rr3ScoopMovies
	if movies == null:
		return false
	if state == "scoop_intro_second":
		_key(KEY_ENTER)
		if not _hold_until(func(): return module.host.use_music_player().current_key() == Rr3Assets.SCOOP_MUSIC):
			return false
	_hold(MID_SEQUENCE_TICKS)
	return _screen() == movies

func _enter_scoop(state: String) -> bool:
	if state.begins_with("scoop_intro") or state == "scoop_deadline":
		return _enter_scoop_movie(state)
	if state == "scoop_demo":
		if not _show(module.show_scoop_board):
			return false
		_hold(MID_SEQUENCE_TICKS)
		return _screen() is Rr3ScoopScreen and _screen().demo != null
	if not _enter_activity(MARKER_ACTIVITY):
		return false
	var screen = _screen() as Rr3ScoopScreen
	if state == "scoop_arrival":
		return _hold_until(func(): return screen.rules.phrase != null) and screen.phase == Rr3ScoopScreen.Phase.BUSY
	if not _scoop_phase(Rr3ScoopScreen.Phase.WAITING):
		return false
	if state == "scoop_waiting":
		return true
	if state == "scoop_replay":
		_press_spot(Rr3ScoopScreen.PHRASE_SPOT)
		_hold(1)
		return screen.phase == Rr3ScoopScreen.Phase.BUSY
	var target = screen.rules.phrase.desk
	if state == "scoop_award":
		screen.rules.points = Rr3ScoopRules.ROUND_POINTS - 2
		_press_spot(Rr3ScoopScreen.DESK_SPOT_PREFIX + str(target))
		return _step_until(func(): return not screen.actors().filter(func(actor): return actor.sheet.key == Rr3Assets.ACTIVITY_AWARD_SHEETS[0]).is_empty())
	if state == "scoop_right" or state == "scoop_points":
		_press_spot(Rr3ScoopScreen.DESK_SPOT_PREFIX + str(target))
		if state == "scoop_right":
			_hold(MID_SEQUENCE_TICKS)
			return screen.phase == Rr3ScoopScreen.Phase.BUSY
		return _step_until(func(): return not screen.frame.meter_pieces.is_empty()) and screen.phase == Rr3ScoopScreen.Phase.BUSY
	var wrong = (target + 1) % Rr3ScoopRules.DESK_COUNT
	for attempt in Rr3ScoopRules.TRY_LIMIT if state == "scoop_reveal" else 1:
		_press_spot(Rr3ScoopScreen.DESK_SPOT_PREFIX + str(wrong))
		if state == "scoop_wrong":
			_hold(MID_SEQUENCE_TICKS)
			return screen.phase == Rr3ScoopScreen.Phase.BUSY
		if state == "scoop_dialog_voices":
			return _step_until(func(): return screen.dialog.text_block != null) and screen.phase == Rr3ScoopScreen.Phase.BUSY
		if not _scoop_phase(Rr3ScoopScreen.Phase.DIALOG):
			return false
		if state == "scoop_dialog":
			return true
		_key(KEY_ENTER)
		if attempt < Rr3ScoopRules.TRY_LIMIT - 1 and not _scoop_phase(Rr3ScoopScreen.Phase.WAITING):
			return false
	_hold(MID_SEQUENCE_TICKS)
	return screen.phase == Rr3ScoopScreen.Phase.BUSY

func _enter_clue(state: String) -> bool:
	ClueSynthetic.install(module.words())
	module.session.set_level(PROFILE_NAME, CLUE_ACTIVITY, 0)
	module.session.set_round_count(PROFILE_NAME, CLUE_ACTIVITY, 0)
	module.session.set_second_instruction_mask(PROFILE_NAME, ALL_INSTRUCTIONS_SEEN)
	if state == "clue_intro":
		return _show(module.show_activity.bind(CLUE_ACTIVITY)) and _screen() is Rr3ClueHoundsMovies and _step_until(func(): return _screen().actor != null)
	if state == "clue_deadline":
		return _show(module.show_clue_deadline.bind(0)) and _screen() is Rr3ClueHoundsMovies
	if not _enter_activity(CLUE_ACTIVITY):
		return false
	var screen = _screen() as Rr3ClueHoundsScreen
	if screen == null:
		return false
	if state == "clue_line":
		return _clue_phase(Rr3ClueHoundsScreen.Phase.LINE)
	if not _clue_phase(Rr3ClueHoundsScreen.Phase.WAITING):
		return false
	match state:
		"clue_waiting":
			return true
		"clue_options":
			_press_spot(Rr3ClueHoundsScreen.OPTIONS_SPOT)
			return module.flow.top_screen() is Rr3OptionsScreen
		"clue_reading":
			_press_spot(Rr3ClueHoundsScreen.SPEAKER_SPOT)
			return screen.reading_clip != ""
		"clue_points":
			_press_spot(Rr3ClueHoundsScreen.WORD_SPOT_PREFIX + str(screen.rules.sentence.group_words(screen.rules.target_group)[0]))
			_press_spot(Rr3ClueHoundsScreen.DONE_SPOT)
			return _step_until(func(): return not screen.frame.meter_pieces.is_empty()) and screen.phase == Rr3ClueHoundsScreen.Phase.BUSY
		"clue_feedback_voices":
			_press_spot(Rr3ClueHoundsScreen.DONE_SPOT)
			return _step_until(func(): return screen.board.feedback_sprite != null)
		"clue_feedback":
			_press_spot(Rr3ClueHoundsScreen.DONE_SPOT)
			return _clue_phase(Rr3ClueHoundsScreen.Phase.FEEDBACK)
	if state != "clue_card":
		return _enter_clue_mystery(screen, state)
	for ii in Rr3ClueHoundsRules.SENTENCE_COUNT * Rr3ClueHoundsRules.TRY_LIMIT:
		if not _clue_phase(Rr3ClueHoundsScreen.Phase.WAITING):
			return false
		_press_spot(Rr3ClueHoundsScreen.DONE_SPOT)
		if not _clue_phase(Rr3ClueHoundsScreen.Phase.FEEDBACK):
			return false
		_key(KEY_ENTER)
	return _step_until(func(): return screen.board.card != null)

func _enter_clue_mystery(screen: Rr3ClueHoundsScreen, state: String) -> bool:
	for ii in Rr3ClueHoundsRules.SENTENCE_COUNT:
		if not _clue_phase(Rr3ClueHoundsScreen.Phase.WAITING):
			return false
		var target = screen.rules.sentence.group_words(screen.rules.target_group)
		_press_spot(Rr3ClueHoundsScreen.WORD_SPOT_PREFIX + str(target[0]))
		_press_spot(Rr3ClueHoundsScreen.DONE_SPOT)
	if state == "clue_award":
		return _step_until(func(): return screen.frame.tokens.size() > 0 and not screen.mystery.is_open())
	if not _step_until(func(): return screen.mystery.view == Rr3ClueHoundsMystery.View.REREAD and screen.phase == Rr3ClueHoundsScreen.Phase.WAITING):
		return false
	if state == "clue_reread":
		return true
	_press_spot(Rr3ClueHoundsScreen.DONE_SPOT)
	if not _step_until(func(): return screen.mystery.view == Rr3ClueHoundsMystery.View.PICTURES and screen.phase == Rr3ClueHoundsScreen.Phase.WAITING):
		return false
	if state == "clue_mystery":
		return true
	if state == "clue_praise":
		_press_spot(Rr3ClueHoundsMystery.PICTURE_SPOT_PREFIX + str(screen.rules.picture_order.find(0)))
	else:
		_key(KEY_LEFT)
	_press_spot(Rr3ClueHoundsScreen.DONE_SPOT)
	return _clue_phase(Rr3ClueHoundsScreen.Phase.FEEDBACK)

func _clue_phase(phase: Rr3ClueHoundsScreen.Phase) -> bool:
	return _step_until(func(): return _screen().phase == phase)

func _enter_peek(state: String) -> bool:
	PeekSynthetic.install(module.words())
	module.session.set_level(PROFILE_NAME, PEEK_ACTIVITY, 0)
	module.session.set_round_count(PROFILE_NAME, PEEK_ACTIVITY, 0)
	module.session.set_second_instruction_mask(PROFILE_NAME, ALL_INSTRUCTIONS_SEEN)
	if state == "peek_deadline":
		return _show(module.show_peek_deadline.bind(0)) and _screen() is Rr3SneakPeekMovies
	if state == "peek_intro" or state == "peek_title":
		return _enter_peek_movies(state)
	if not _enter_activity(PEEK_ACTIVITY):
		return false
	var screen = _screen() as Rr3SneakPeekScreen
	if screen == null:
		return false
	if state == "peek_line":
		return _peek_phase(Rr3SneakPeekScreen.Phase.LINE)
	if not _peek_phase(Rr3SneakPeekScreen.Phase.WAITING):
		return false
	if ["peek_award", "peek_cartoon_screen", "peek_cartoon"].has(state):
		return _enter_peek_reward(screen, state)
	match state:
		"peek_waiting":
			return true
		"peek_options":
			_press_spot(Rr3SneakPeekScreen.OPTIONS_SPOT)
			return module.flow.top_screen() is Rr3OptionsScreen
		"peek_reading":
			_press_spot(Rr3SneakPeekScreen.PLATE_SPOT)
			return _peek_phase(Rr3SneakPeekScreen.Phase.READING)
		"peek_points":
			_press_spot(Rr3SneakPeekScreen.CHOICE_SPOT_PREFIX + str(screen.rules.correct_position))
			return _step_until(func(): return not screen.frame.meter_pieces.is_empty())
	var wrong = Rr3SneakPeekScreen.CHOICE_SPOT_PREFIX + str((screen.rules.correct_position + 1) % Rr3SneakPeekRules.CHOICE_COUNT)
	_press_spot(wrong)
	if state == "peek_feedback_voices":
		return _step_until(func(): return screen.board.bubble.visible)
	if not _peek_phase(Rr3SneakPeekScreen.Phase.FEEDBACK):
		return false
	if state == "peek_feedback":
		return true
	_key(KEY_ENTER)
	for ii in Rr3SneakPeekRules.QUESTION_COUNT * Rr3SneakPeekRules.TRY_LIMIT - 1:
		if not _peek_phase(Rr3SneakPeekScreen.Phase.WAITING):
			return false
		_press_spot(Rr3SneakPeekScreen.CHOICE_SPOT_PREFIX + str((screen.rules.correct_position + 1) % Rr3SneakPeekRules.CHOICE_COUNT))
		if not _peek_phase(Rr3SneakPeekScreen.Phase.FEEDBACK):
			return false
		_key(KEY_ENTER)
	return _step_until(func(): return screen.board.card != null)

func _enter_peek_movies(state: String) -> bool:
	if not _show(module.show_activity.bind(PEEK_ACTIVITY)) or not _screen() is Rr3SneakPeekMovies:
		return false
	if not _step_until(func(): return _screen().part == Rr3SneakPeekMovies.Part.MOVIE):
		return false
	if state == "peek_intro":
		return true
	var scene: Dictionary = _screen().scene
	_key(KEY_ENTER)
	if not _step_until(func(): return _screen().scene != scene):
		return false
	_key(KEY_ENTER)
	return _step_until(func(): return _screen().part == Rr3SneakPeekMovies.Part.TITLE)

func _enter_peek_reward(screen: Rr3SneakPeekScreen, state: String) -> bool:
	for ii in Rr3SneakPeekRules.QUESTION_COUNT:
		if not _peek_phase(Rr3SneakPeekScreen.Phase.WAITING):
			return false
		_press_spot(Rr3SneakPeekScreen.CHOICE_SPOT_PREFIX + str(screen.rules.correct_position))
	if state == "peek_award":
		return _step_until(func(): return not screen.actors().is_empty())
	if not _peek_phase(Rr3SneakPeekScreen.Phase.MENU):
		return false
	if state == "peek_cartoon_screen":
		return true
	_press_spot(Rr3SneakPeekCartoon.SPOT_PREFIX + str(Rr3SneakPeekCartoon.CartoonButton.CARTOON))
	return _step_until(func(): return screen.cartoon.actor != null)

func _peek_phase(phase: Rr3SneakPeekScreen.Phase) -> bool:
	return _step_until(func(): return _screen().phase == phase)

func _enter_ed_words(state: String) -> bool:
	EdSynthetic.install(module.words())
	module.session.set_level(PROFILE_NAME, ED_ACTIVITY, 0)
	module.session.set_round_count(PROFILE_NAME, ED_ACTIVITY, 0)
	module.session.set_second_instruction_mask(PROFILE_NAME, ALL_INSTRUCTIONS_SEEN)
	if state == "ed_intro":
		return _show(module.show_activity.bind(ED_ACTIVITY)) and _screen() is Rr3EdWordsMovies
	if state == "ed_deadline":
		return _show(module.show_ed_words_deadline.bind(0)) and _screen() is Rr3EdWordsMovies
	if state == "ed_line":
		return _show(module.show_ed_words_board.bind(true)) and _ed_phase(Rr3EdWordsScreen.Phase.INTRO_LINE)
	if not _enter_activity(ED_ACTIVITY):
		return false
	var screen = _screen() as Rr3EdWordsScreen
	if screen == null or not _ed_phase(Rr3EdWordsScreen.Phase.PART):
		return false
	var right = Rr3EdWordsScreen.PART_SPOT_PREFIX + str(screen.rules.correct_position)
	var wrong = Rr3EdWordsScreen.PART_SPOT_PREFIX + str((screen.rules.correct_position + 1) % Rr3EdWordsRules.CHOICE_COUNT)
	match state:
		"ed_part":
			return true
		"ed_options":
			_press_spot(Rr3EdWordsScreen.OPTIONS_SPOT)
			return module.flow.top_screen() is Rr3OptionsScreen
		"ed_feedback_voices":
			_press_spot(wrong)
			return _step_until(func(): return screen.board.bubble.visible)
		"ed_feedback":
			_press_spot(wrong)
			return _ed_phase(Rr3EdWordsScreen.Phase.FEEDBACK)
	_press_spot(right)
	if not _ed_phase(Rr3EdWordsScreen.Phase.PHRASE):
		return false
	match state:
		"ed_phrase":
			return true
		"ed_typing":
			_press_spot(Rr3EdWordsScreen.ROW_SPOT_PREFIX + str(Rr3EdWordsRules.TYPED_ROW))
			if not _ed_phase(Rr3EdWordsScreen.Phase.TYPING):
				return false
			_type_text(TYPED_TEXT)
			return module.host.text_entry_active
	_press_spot(Rr3EdWordsScreen.ROW_SPOT_PREFIX + "0")
	if state == "ed_points":
		return _step_until(func(): return not screen.frame.meter_pieces.is_empty())
	for ii in Rr3EdWordsRules.SENTENCE_COUNT - 1:
		if not _ed_phase(Rr3EdWordsScreen.Phase.PART):
			return false
		_press_spot(Rr3EdWordsScreen.PART_SPOT_PREFIX + str(screen.rules.correct_position))
		if not _ed_phase(Rr3EdWordsScreen.Phase.PHRASE):
			return false
		_press_spot(Rr3EdWordsScreen.ROW_SPOT_PREFIX + "0")
	if not _ed_phase(Rr3EdWordsScreen.Phase.PAGE):
		return false
	if state == "ed_page":
		return true
	_press_spot(Rr3EdWordsScreen.DONE_SPOT)
	if state == "ed_award":
		return _step_until(func(): return not screen.actors().is_empty())
	return _ed_phase(Rr3EdWordsScreen.Phase.PRAISE)

func _ed_phase(phase: Rr3EdWordsScreen.Phase) -> bool:
	return _step_until(func(): return _screen().phase == phase)
