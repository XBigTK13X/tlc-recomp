extends "res://testing/suites/shell_test_support.gd".ShellHarness

const ACT_LIMIT = 4000

var module: Rr3Module
var mistakes = 0
var cartoon_watched = false

func step(count: int = 1) -> void:
	for ii in count:
		super.step(1)
		finish_voices()

func top() -> TlcScreen:
	return module.flow.top_screen()

func between_stories() -> bool:
	var screen = top()
	if screen is Rr3ScoopScreen:
		return screen.phase == Rr3ScoopScreen.Phase.WAITING
	if screen is Rr3ClueHoundsScreen:
		return screen.phase == Rr3ClueHoundsScreen.Phase.WAITING and not screen.mystery.is_open()
	if screen is Rr3SneakPeekScreen:
		return screen.phase == Rr3SneakPeekScreen.Phase.WAITING
	return screen is Rr3EdWordsScreen and screen.phase == Rr3EdWordsScreen.Phase.PART

func settle() -> void:
	step_until(func(): return not module.has_pending_change() and not module.dissolve.is_running(), 800)

func click_rect(rect: Rect2i) -> void:
	click(Vector2(rect.get_center()))

func click_spot(spot_name: String) -> void:
	click(Vector2(top().hotspots.spot_rect(spot_name).get_center()))

func type_text(text: String) -> void:
	for character in text:
		var event = InputEventKey.new()
		event.pressed = true
		event.unicode = character.unicode_at(0)
		event.keycode = OS.find_keycode_from_string(character.to_upper())
		module.flow.handle_input(event)
		step()

func play_until(condition: Callable) -> bool:
	for ii in ACT_LIMIT:
		if condition.call():
			return true
		if not module.has_pending_change() and not module.dissolve.is_running():
			_act()
		step()
	return false

func _act() -> void:
	var screen = top()
	if screen is Rr3InstructionDialog:
		press(KEY_ENTER)
	elif screen is Rr3ScoopScreen:
		_act_scoop(screen)
	elif screen is Rr3ClueHoundsScreen:
		_act_clue(screen)
	elif screen is Rr3SneakPeekScreen:
		_act_peek(screen)
	elif screen is Rr3EdWordsScreen:
		_act_ed_words(screen)
	elif not screen is Rr3MainMenuScreen and not screen is Rr3PressScreen and not screen is Rr3SignInScreen:
		press(KEY_SPACE)

func _act_scoop(screen: Rr3ScoopScreen) -> void:
	if screen.phase == Rr3ScoopScreen.Phase.DIALOG:
		press(KEY_ENTER)
	elif screen.phase == Rr3ScoopScreen.Phase.WAITING:
		var offset = 1 if screen.rules.wrong_count < mistakes else 0
		click_spot(Rr3ScoopScreen.DESK_SPOT_PREFIX + str((screen.rules.phrase.desk + offset) % Rr3ScoopRules.DESK_COUNT))

func _act_clue(screen: Rr3ClueHoundsScreen) -> void:
	if screen.phase == Rr3ClueHoundsScreen.Phase.FEEDBACK:
		press(KEY_ENTER)
	elif screen.phase != Rr3ClueHoundsScreen.Phase.WAITING:
		return
	elif screen.mystery.view == Rr3ClueHoundsMystery.View.PICTURES:
		var order = screen.rules.picture_order
		var answer = order.find(int(screen.rules._story.pictures[0]))
		var offset = 1 if screen.rules.mystery_wrong < mistakes else 0
		click_spot(Rr3ClueHoundsMystery.PICTURE_SPOT_PREFIX + str((answer + offset) % order.size()))
		click_spot(Rr3ClueHoundsScreen.DONE_SPOT)
	elif screen.mystery.is_open():
		click_spot(Rr3ClueHoundsScreen.DONE_SPOT)
	else:
		_answer_clue(screen)

func _answer_clue(screen: Rr3ClueHoundsScreen) -> void:
	var rules = screen.rules
	var group = rules.target_group
	if rules.try_index < mistakes:
		group = (group + 1) % rules.sentence.group_count()
	var chosen = rules.sentence.group_words(group)
	for ii in rules.selected.size():
		if rules.selected[ii] and (not chosen.has(ii)) and not Rr3ClueHoundsRules.selects_phrases(rules.level):
			click_spot(Rr3ClueHoundsScreen.WORD_SPOT_PREFIX + str(ii))
	for ii in chosen:
		if not rules.selected[ii]:
			click_spot(Rr3ClueHoundsScreen.WORD_SPOT_PREFIX + str(ii))
	click_spot(Rr3ClueHoundsScreen.DONE_SPOT)

func _act_peek(screen: Rr3SneakPeekScreen) -> void:
	if screen.phase == Rr3SneakPeekScreen.Phase.FEEDBACK:
		press(KEY_ENTER)
	elif screen.phase == Rr3SneakPeekScreen.Phase.WAITING:
		cartoon_watched = false
		var offset = 1 if screen.rules.wrong_tries < mistakes else 0
		click_spot(Rr3SneakPeekScreen.CHOICE_SPOT_PREFIX + str((screen.rules.correct_position + offset) % Rr3SneakPeekRules.CHOICE_COUNT))
	elif screen.phase == Rr3SneakPeekScreen.Phase.MENU:
		var button = Rr3SneakPeekCartoon.CartoonButton.DONE if cartoon_watched else Rr3SneakPeekCartoon.CartoonButton.CARTOON
		cartoon_watched = true
		click_spot(Rr3SneakPeekCartoon.SPOT_PREFIX + str(button))

func _act_ed_words(screen: Rr3EdWordsScreen) -> void:
	match screen.phase:
		Rr3EdWordsScreen.Phase.FEEDBACK, Rr3EdWordsScreen.Phase.PAGE, Rr3EdWordsScreen.Phase.INTRO_LINE:
			press(KEY_ENTER)
		Rr3EdWordsScreen.Phase.PART:
			var offset = 1 if screen.rules.wrong_tries < mistakes else 0
			click_spot(Rr3EdWordsScreen.PART_SPOT_PREFIX + str((screen.rules.correct_position + offset) % Rr3EdWordsRules.CHOICE_COUNT))
		Rr3EdWordsScreen.Phase.PHRASE:
			click_spot(Rr3EdWordsScreen.ROW_SPOT_PREFIX + str(screen.rules.sentence_index % Rr3EdWordsRules.CHOICE_COUNT))
		Rr3EdWordsScreen.Phase.TYPING:
			type_text("zib zan")
			press(KEY_ENTER)

func _module() -> TlcShellModule:
	return module
