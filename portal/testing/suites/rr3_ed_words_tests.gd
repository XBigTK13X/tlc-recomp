extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const ErrorCounter = preload("res://testing/suites/error_counter.gd")
const PACK_PATH = "res://retail/rr3.tlczip"
const SAVE_DIRECTORY = "user://test_rr3_ed_words/"
const PROFILE_NAME = "Amy"
const ED_WORDS = "ed_words"
const ALL_INSTRUCTIONS_SEEN = 0xFFFFF
const STEP_LIMIT = 800
const SEED = 11
const LONG_STORY_LINES = 12

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: Rr3Module
	var played: Array = []

	func screen() -> Rr3EdWordsScreen:
		return module.flow.base_screen() as Rr3EdWordsScreen

	func record(key: String) -> void:
		played.append(key)

	func wait_phase(phase: Rr3EdWordsScreen.Phase) -> bool:
		return step_until(func(): return screen() != null and screen().phase == phase, STEP_LIMIT) >= 0

	func click_rect(rect: Rect2i) -> void:
		click(Vector2(rect.get_center()))

	func click_part(position_index: int) -> void:
		click_rect(Rr3Assets.ED_WORDS_PART_BUTTON_RECTS[position_index])

	func click_row(row: int) -> void:
		click_rect(Rr3Assets.ED_WORDS_PHRASE_ROW_RECTS[row])

	func wrong_position() -> int:
		return (screen().rules.correct_position + 1) % Rr3EdWordsRules.CHOICE_COUNT

	func answer(correct: bool) -> void:
		wait_phase(Rr3EdWordsScreen.Phase.PART)
		click_part(screen().rules.correct_position if correct else wrong_position())

	func close_feedback() -> void:
		wait_phase(Rr3EdWordsScreen.Phase.FEEDBACK)
		press(KEY_ENTER)

	func to_phrases() -> void:
		answer(true)
		wait_phase(Rr3EdWordsScreen.Phase.PHRASE)

	func to_typing() -> void:
		to_phrases()
		click_row(Rr3EdWordsRules.TYPED_ROW)
		wait_phase(Rr3EdWordsScreen.Phase.TYPING)

	func to_page(wrong_tries: int = 2) -> void:
		for ii in Rr3EdWordsRules.SENTENCE_COUNT:
			if ii == 0:
				for jj in wrong_tries:
					answer(false)
					close_feedback()
			to_phrases()
			click_row(0)
		wait_phase(Rr3EdWordsScreen.Phase.PAGE)

	func type_text(text: String) -> void:
		for character in text:
			var event = InputEventKey.new()
			event.pressed = true
			event.unicode = character.unicode_at(0)
			module.flow.handle_input(event)

	func effect(entry: int) -> String:
		return module.bank_sound(Rr3Assets.ED_WORDS_BOARD_BANK, entry)

	func wording(string_name: String, part: int) -> String:
		return module.clean_text(module.words().ui_string(string_name).replace("%s", module.words().sentence_part_label(Rr3Assets.ED_WORDS_PART_KEYS[part])))

	func joined(block: TlcTextBlock) -> String:
		return "".join(block.runs.map(func(run): return run.text))

	func _module() -> TlcShellModule:
		return module

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	var counter = ErrorCounter.new()
	OS.add_logger(counter)
	_test_layout(runner)
	_test_part_input(runner)
	_test_wrong(runner)
	_test_reveal(runner)
	_test_voice_off(runner)
	_test_phrase(runner)
	_test_typing(runner)
	_test_page(runner)
	_test_exits(runner)
	_test_instruction_and_options(runner)
	await runner.get_tree().process_frame
	OS.remove_logger(counter)
	var errors = counter.messages.filter(func(message): return not message.begins_with("FAIL: "))
	runner.assert_true(errors.is_empty(), "Ed Words logs no errors " + str(errors))

func _start(runner: Node, level: int = 0, rounds: int = 0, instructions_seen: bool = true, voice: bool = true) -> Harness:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var session = Rr3Session.load_from(SAVE_DIRECTORY)
	session.create_profile(PROFILE_NAME)
	session.set_active_profile(PROFILE_NAME)
	session.set_level(PROFILE_NAME, ED_WORDS, level)
	session.set_round_count(PROFILE_NAME, ED_WORDS, rounds)
	session.set_voice_enabled(voice)
	if instructions_seen:
		session.set_level_instruction_mask(PROFILE_NAME, ALL_INSTRUCTIONS_SEEN)
	session.save()
	var harness = Harness.new()
	harness.attach(runner, "rr3", ShellTestSupport.SharedPacks.open_path(PACK_PATH), SAVE_DIRECTORY)
	harness.module = Rr3Module.new()
	harness.start_module()
	harness.module.stage.random.seed = SEED
	harness.host.sound.finished.connect(harness.record)
	harness.module.show_ed_words_board(false)
	harness.step_until(func(): return harness.screen() != null, STEP_LIMIT)
	return harness

func _test_layout(runner: Node) -> void:
	var harness = _start(runner, 1, 3)
	harness.wait_phase(Rr3EdWordsScreen.Phase.PART)
	var screen = harness.screen()
	var board = screen.board
	runner.assert_true(screen.stage.palette_key == Rr3Assets.ED_WORDS_PALETTE, "the board palette is set")
	var window = board.get_child(0) as TlcInkRect
	runner.assert_true(window.rect == Rr3Assets.ED_WORDS_STORY_RECT and window.ink == Rr3Assets.ED_WORDS_STORY_FILL_INK, "the story window is filled")
	runner.assert_true(screen.frame.tokens.size() == 3 and screen.frame.digit.cel == Rr3Assets.ACTIVITY_LEVEL_DIGIT_FIRST_CEL + 1, "stored tokens and the level digit show")
	runner.assert_true(harness.joined(board.story_block).count(Rr3EdWordsRules.BLANK) == 5, "the template shows 5 blanks")
	runner.assert_true(board.blank_fill.visible and board.blank_fill.ink == Rr3Assets.ED_WORDS_BLANK_FILL_INK and board.scroll_pixels == 0, "the first blank is filled and the window is at the top")
	var cels = board.button_sprites.map(func(sprite): return sprite.cel)
	runner.assert_true(cels == Array(screen.rules.choices) and board.highlight == null, "three part buttons without a highlight")
	runner.assert_true(screen.frame.prompt_index == Rr3Assets.ED_WORDS_PROMPT_PART, "the part prompt shows at 0 points")
	harness.to_phrases()
	harness.click_row(0)
	harness.wait_phase(Rr3EdWordsScreen.Phase.PART)
	runner.assert_true(screen.frame.meter_pieces.size() == 2, "the meter shows once points exist")
	var advance = board.story_block.line_advance()
	var blank = board.blank_rect(screen.rules.story_segments())
	var hidden = board.line_count * advance - Rr3Assets.ED_WORDS_STORY_VISIBLE_HEIGHT
	runner.assert_true(board.scroll_pixels == clampi(blank.position.y - Rr3Assets.ED_WORDS_BLANK_SCROLL_MARGIN, 0, maxi(0, hidden)), "the current blank scrolls to 77 px from the top")
	runner.assert_true(board.blank_fill.rect.position.y == Rr3Assets.ED_WORDS_STORY_TEXT_ORIGIN.y + blank.position.y - board.scroll_pixels, "the highlight follows the blank")
	harness.stop()

func _test_part_input(runner: Node) -> void:
	var harness = _start(runner)
	harness.wait_phase(Rr3EdWordsScreen.Phase.PART)
	var screen = harness.screen()
	harness.press(KEY_LEFT)
	runner.assert_true(screen.rules.part_focus == 2 and screen.board.focused == 2 and screen.board.highlight != null, "Left wraps the highlight")
	harness.press(KEY_RIGHT)
	runner.assert_true(screen.board.focused == 0, "Right wraps back")
	harness.press(KEY_UP)
	harness.press(KEY_SPACE)
	runner.assert_true(screen.phase == Rr3EdWordsScreen.Phase.PART and screen.board.focused == 0, "other keys do nothing")
	while screen.rules.part_focus != screen.rules.correct_position:
		harness.press(KEY_RIGHT)
	harness.press(KEY_ENTER)
	harness.step(1)
	runner.assert_true(harness.played.has(harness.effect(Rr3Assets.ED_WORDS_EFFECT_CHOSEN)), "choosing plays effect 7")
	harness.step(Rr3Assets.ED_WORDS_PART_DELAY_TICKS - 2)
	runner.assert_true(screen.rules.phase == Rr3EdWordsRules.Phase.PART, "Enter waits before judging")
	harness.step(2)
	runner.assert_true(screen.rules.phase == Rr3EdWordsRules.Phase.PHRASE, "Enter chooses after 8 ticks")
	harness.stop()
	harness = _start(runner)
	harness.answer(true)
	runner.assert_true(harness.screen().rules.phase != Rr3EdWordsRules.Phase.PART or harness.screen().phase == Rr3EdWordsScreen.Phase.BUSY, "a click is taken")
	harness.step(Rr3Assets.ED_WORDS_PART_CLICK_TICKS - 2)
	runner.assert_true(harness.screen().rules.phase == Rr3EdWordsRules.Phase.PART and harness.screen().board.highlight != null, "a click shows the choice first")
	harness.step(3)
	runner.assert_true(harness.screen().rules.phase == Rr3EdWordsRules.Phase.PHRASE, "a click chooses after 500 ms")
	harness.stop()

func _test_wrong(runner: Node) -> void:
	var harness = _start(runner)
	harness.wait_phase(Rr3EdWordsScreen.Phase.PART)
	var screen = harness.screen()
	harness.played.clear()
	harness.answer(false)
	harness.wait_phase(Rr3EdWordsScreen.Phase.LINE)
	var chosen = screen.rules.feedback_part
	var entries = Rr3Assets.ed_words_feedback_voices(screen.rules.last_feedback, chosen)
	runner.assert_true(screen.board.bubble.visible and screen.frame.prompt_index == Rr3Assets.ED_WORDS_PROMPT_FEEDBACK, "the bubble and prompt 1 show")
	var expected_string = Rr3Assets.ED_WORDS_FEEDBACK_STRINGS[screen.rules.last_feedback]
	runner.assert_true(harness.joined(screen.board.bubble_block) == harness.wording(expected_string, chosen), "the bubble has the feedback text")
	harness.wait_phase(Rr3EdWordsScreen.Phase.FEEDBACK)
	var clips = entries.filter(func(entry): return entry is String)
	runner.assert_true(clips.all(func(clip): return harness.played.has(clip)), "the feedback clips play " + str(clips))
	harness.click_rect(Rr3Assets.ED_WORDS_CLOSE_RECTS[0])
	runner.assert_true(harness.wait_phase(Rr3EdWordsScreen.Phase.PART), "a click closes the feedback")
	runner.assert_true(screen.board.focused == Rr3EdWordsBoard.NO_FOCUS and screen.board.highlight == null, "the buttons return without a highlight")
	runner.assert_true(not screen.board.bubble.visible and screen.rabbit.actor == null and screen.rules.wrong_tries == 1, "the rabbit leaves and the try counts")
	harness.answer(false)
	harness.wait_phase(Rr3EdWordsScreen.Phase.LINE)
	harness.press(KEY_ENTER)
	runner.assert_true(harness.wait_phase(Rr3EdWordsScreen.Phase.FEEDBACK) and harness.screen().was_cut(), "Enter skips the talk")
	harness.press(KEY_ENTER)
	runner.assert_true(harness.wait_phase(Rr3EdWordsScreen.Phase.PART), "Enter closes the second feedback")
	harness.stop()

func _test_reveal(runner: Node) -> void:
	var harness = _start(runner)
	for ii in Rr3EdWordsRules.TRY_LIMIT - 1:
		harness.answer(false)
		harness.close_feedback()
	harness.answer(false)
	harness.wait_phase(Rr3EdWordsScreen.Phase.FEEDBACK)
	var screen = harness.screen()
	runner.assert_true(screen.frame.prompt_index == Rr3Assets.ED_WORDS_PROMPT_CLOSE, "the third try shows prompt 7")
	harness.press(KEY_ENTER)
	runner.assert_true(harness.wait_phase(Rr3EdWordsScreen.Phase.PHRASE), "the third wrong try leads to the phrases")
	harness.click_row(0)
	harness.wait_phase(Rr3EdWordsScreen.Phase.PART)
	runner.assert_true(screen.rules.points == 0 and screen.rules.sentence_index == 1, "a revealed blank adds no points")
	harness.stop()

func _test_voice_off(runner: Node) -> void:
	var harness = _start(runner, 0, 0, true, false)
	harness.wait_phase(Rr3EdWordsScreen.Phase.PART)
	harness.played.clear()
	harness.answer(false)
	var bubble_effect = harness.effect(Rr3Assets.ED_WORDS_EFFECT_BUBBLE)
	runner.assert_true(harness.step_until(func(): return harness.played.has(bubble_effect), STEP_LIMIT) >= 0, "voice off plays effect 12")
	runner.assert_true(harness.screen().rabbit.actor.track_index == Rr3Assets.ED_WORDS_FEEDBACK_TRACKS[0], "the rabbit rests before it talks")
	harness.wait_phase(Rr3EdWordsScreen.Phase.FEEDBACK)
	runner.assert_true(not harness.played.any(func(key): return key.begins_with(Rr3Assets.ED_WORDS_VOICE_CONTAINER + ":")), "voice off speaks nothing")
	harness.stop()

func _test_phrase(runner: Node) -> void:
	var harness = _start(runner)
	harness.to_phrases()
	var screen = harness.screen()
	var board = screen.board
	var part = screen.rules.correct_part()
	runner.assert_true(harness.joined(board.label_block) == harness.module.words().ed_words_box_label(part), "the box label names the correct part")
	runner.assert_true(board.row_blocks.size() == 3 and harness.joined(board.row_blocks[0]) == screen.rules.phrase_options()[0], "two phrases and the type line show")
	runner.assert_true(harness.joined(board.row_blocks[2]) == harness.wording(Rr3Assets.ED_WORDS_TYPE_OWN_STRING, part), "the type-own line shows")
	runner.assert_true(board.focused == 0 and board.row_fills[0].ink == 160 and screen.frame.prompt_index == Rr3Assets.ED_WORDS_PROMPT_PHRASE, "the first phrase is highlighted with prompt 11")
	harness.press(KEY_UP)
	runner.assert_true(board.focused == 2 and board.row_fills[2].ink == 160, "Up wraps the highlight")
	harness.press(KEY_DOWN)
	harness.press(KEY_DOWN)
	harness.press(KEY_LEFT)
	runner.assert_true(board.focused == 1, "Down moves and Left does nothing")
	var phrase = screen.rules.phrase_options()[1]
	harness.press(KEY_ENTER)
	harness.step(1)
	var point_effect = harness.effect(Rr3Assets.ED_WORDS_EFFECT_POINT)
	runner.assert_true(screen.frame.meter_pieces.size() == 1 and harness.played.has(point_effect), "the first point plays effect 5")
	harness.step(4)
	runner.assert_true(screen.frame.meter_pieces.size() == 1, "points are 500 ms apart")
	harness.step(2)
	runner.assert_true(screen.frame.meter_pieces.size() == 2 and screen.rules.filled == [phrase], "the second point follows")
	harness.step(10)
	runner.assert_true(screen.rules.sentence_index == 0 and board.blank_fill.visible, "the last point rests with the blank still marked")
	harness.stop()

func _test_typing(runner: Node) -> void:
	var harness = _start(runner)
	harness.to_typing()
	var screen = harness.screen()
	var field = screen.board.field
	runner.assert_true(harness.host.text_entry_active and field != null and screen.frame.prompt_index == Rr3Assets.ED_WORDS_PROMPT_TYPING, "text entry opens with prompt 12")
	harness.type_text("Ab c")
	harness.press(KEY_BACKSPACE)
	runner.assert_true(field.text == "Ab " and harness.played.has(harness.effect(Rr3Assets.ED_WORDS_EFFECT_KEY)), "typing keeps case and plays effect 6")
	harness.type_text("i".repeat(40))
	runner.assert_true(field.text.length() == Rr3EdWordsRules.TYPED_LIMIT, "23 characters at most")
	harness.press(KEY_ENTER)
	harness.wait_phase(Rr3EdWordsScreen.Phase.PART)
	var typed = screen.board.story_block.runs.filter(func(run): return run.ink == Rr3Assets.ED_WORDS_PHRASE_INK_IN_STORY)
	runner.assert_true(typed.size() == 1 and typed[0].text == "Ab " + "i".repeat(20), "the typed text enters the story in ink 96")
	runner.assert_true(not harness.host.text_entry_active, "text entry closes")
	harness.to_typing()
	harness.type_text("W".repeat(30))
	var font = screen.stage.pack.font(Rr3Assets.FONT)
	var wide = screen.board.field.text
	runner.assert_true(font.measure(wide.left(-1)) < Rr3Assets.ED_WORDS_ENTRY_WIDTH and (wide.length() == 23 or font.measure(wide) >= Rr3Assets.ED_WORDS_ENTRY_WIDTH), "the width limit holds")
	harness.click_rect(Rr3Assets.ED_WORDS_ENTRY_CONFIRM_RECT)
	harness.wait_phase(Rr3EdWordsScreen.Phase.PART)
	runner.assert_true(screen.rules.filled.back() == wide, "a tap below the panel accepts")
	harness.to_typing()
	harness.press(KEY_ENTER)
	harness.wait_phase(Rr3EdWordsScreen.Phase.PART)
	runner.assert_true(screen.rules.filled.size() == 3 and screen.rules.filled.back() == "", "an empty phrase is accepted")
	harness.stop()

func _test_page(runner: Node) -> void:
	var harness = _start(runner)
	harness.wait_phase(Rr3EdWordsScreen.Phase.PART)
	harness.screen().rules.story.template += "\r".repeat(LONG_STORY_LINES) + "."
	harness.to_page()
	var screen = harness.screen()
	var board = screen.board
	var maximum = board.line_count - Rr3Assets.ED_WORDS_SCROLL_PAGE
	runner.assert_true(screen.rules.filled.all(func(phrase): return harness.joined(board.story_block).contains(phrase)), "the page has all 5 phrases")
	runner.assert_true(board.scroll_bar.visible and board.scroll_bar.maximum == maximum and board.scroll_pixels == 0, "the page starts at line 0")
	harness.press(KEY_DOWN)
	runner.assert_true(board.scroll_pixels == board.story_block.line_advance(), "Down scrolls a line")
	harness.press(KEY_PAGEDOWN)
	runner.assert_true(board.scroll_bar.value == mini(maximum, 10), "Page Down scrolls 9 lines")
	harness.press(KEY_PAGEUP)
	harness.press(KEY_UP)
	runner.assert_true(board.scroll_bar.value == 0, "Page Up and Up return to the top")
	harness.click(Vector2(Rr3Assets.ED_WORDS_SCROLL_BAR_RECT.get_center().x, Rr3Assets.ED_WORDS_SCROLL_BAR_RECT.end.y - 3))
	runner.assert_true(board.scroll_bar.value == 1 and board.scroll_pixels == board.story_block.line_advance(), "the scroll bar arrow scrolls")
	board.scroll_bar.cancel()
	var first_story = screen.rules.story_index
	harness.press(KEY_ENTER)
	harness.step(1)
	runner.assert_true(harness.played.has(harness.effect(Rr3Assets.ED_WORDS_EFFECT_DONE)) and board.highlight != null, "DONE plays effect 13 and highlights")
	harness.step(Rr3Assets.ED_WORDS_DONE_TICKS - 2)
	runner.assert_true(board.scroll_bar.visible, "DONE waits 500 ms")
	harness.wait_phase(Rr3EdWordsScreen.Phase.PART)
	runner.assert_true(screen.rules.story_index != first_story and screen.rules.filled.is_empty() and not board.scroll_bar.visible, "the next story starts")
	harness.to_page()
	harness.click_rect(Rr3Assets.ED_WORDS_DONE_RECT)
	runner.assert_true(harness.wait_phase(Rr3EdWordsScreen.Phase.PART), "a DONE click continues")
	harness.stop()

func _test_exits(runner: Node) -> void:
	var states = {
		"part choice": func(harness: Harness): harness.wait_phase(Rr3EdWordsScreen.Phase.PART),
		"phrase choice": func(harness: Harness): harness.to_phrases(),
		"typed entry": func(harness: Harness): harness.to_typing(),
		"feedback": func(harness: Harness):
			harness.answer(false)
			harness.wait_phase(Rr3EdWordsScreen.Phase.FEEDBACK),
		"story page": func(harness: Harness): harness.to_page(),
	}
	for state_name in states:
		for exit_kind in ["Escape", "back region"]:
			var harness = _start(runner)
			states[state_name].call(harness)
			match exit_kind:
				"Escape":
					harness.press(KEY_ESCAPE)
				"back region":
					harness.click_rect(Rr3Assets.ACTIVITY_BACK_RECT)
			var left = harness.step_until(func(): return harness.module.flow.base_screen() is Rr3MainMenuScreen, STEP_LIMIT) >= 0
			runner.assert_true(left and not harness.host.text_entry_active, exit_kind + " leaves from " + state_name)
			harness.stop()

func _test_instruction_and_options(runner: Node) -> void:
	var harness = _start(runner, 0, 2, false)
	harness.step_until(func(): return not harness.module.flow.overlays().is_empty(), STEP_LIMIT)
	runner.assert_true(not harness.module.flow.overlays().is_empty(), "the level instruction shows when unseen")
	harness.stop()
	harness = _start(runner, 0, 2)
	harness.wait_phase(Rr3EdWordsScreen.Phase.PART)
	harness.click_rect(Rr3Assets.ACTIVITY_OPTIONS_BUTTON_RECT)
	runner.assert_true(harness.module.flow.top_screen() is Rr3OptionsScreen, "the options overlay opens")
	harness.module.flow.pop_overlay()
	var previous = harness.screen().get_instance_id()
	harness.module.session.set_level(PROFILE_NAME, ED_WORDS, 2)
	harness.module.session.set_round_count(PROFILE_NAME, ED_WORDS, 0)
	harness.module.restart_activity(ED_WORDS)
	harness.step_until(func(): return harness.screen() != null and harness.screen().get_instance_id() != previous, STEP_LIMIT)
	harness.wait_phase(Rr3EdWordsScreen.Phase.PART)
	runner.assert_true(harness.screen().rules.level == 2 and harness.screen().frame.tokens.is_empty(), "a level change restarts on the board")
	harness.stop()
