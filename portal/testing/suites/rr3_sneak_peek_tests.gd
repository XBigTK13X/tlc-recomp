extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const ErrorCounter = preload("res://testing/suites/error_counter.gd")
const PACK_PATH = "res://retail/rr3.tlczip"
const SAVE_DIRECTORY = "user://test_rr3_sneak_peek/"
const PROFILE_NAME = "Amy"
const PEEK = "sneak_peek"
const ALL_INSTRUCTIONS_SEEN = 0xFFFFF
const STEP_LIMIT = 800
const SEED = 11

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: Rr3Module
	var played: Array = []
	var played_ticks: Array = []

	func screen() -> Rr3SneakPeekScreen:
		return module.flow.base_screen() as Rr3SneakPeekScreen

	func record(key: String) -> void:
		played.append(key)
		played_ticks.append(host.clock.tick_count)

	func step(count: int = 1) -> void:
		for ii in count:
			super.step(1)
			if finishes_sounds:
				finish_voices()

	func wait_phase(phase: Rr3SneakPeekScreen.Phase) -> bool:
		return step_until(func(): return screen() != null and screen().phase == phase, STEP_LIMIT) >= 0

	func waiting() -> bool:
		return wait_phase(Rr3SneakPeekScreen.Phase.WAITING)

	func click_rect(rect: Rect2i) -> void:
		click(Vector2(rect.get_center()))

	func click_choice(position_index: int) -> void:
		click_rect(screen().board.choice_regions[position_index])

	func wrong_position() -> int:
		return (screen().rules.correct_position + 1) % Rr3SneakPeekRules.CHOICE_COUNT

	func answer(correct: bool) -> void:
		waiting()
		click_choice(screen().rules.correct_position if correct else wrong_position())

	func close_feedback() -> void:
		wait_phase(Rr3SneakPeekScreen.Phase.FEEDBACK)
		press(KEY_ENTER)

	func fail_question() -> void:
		for ii in Rr3SneakPeekRules.TRY_LIMIT:
			answer(false)
			close_feedback()

	func effect(entry: int) -> String:
		return module.bank_sound(Rr3Assets.SNEAK_PEEK_BOARD_BANK, entry)

	func line(sound_id: int) -> String:
		return Rr3Assets.peek_line_voice(sound_id)

	func wording(string_name: String, parts: Array = []) -> String:
		return module.clean_text(module.words().ui_string(string_name).replace("%s", module.words().peek_order_text(parts)))

	func plate_text() -> String:
		return "".join(screen().board.plate_block.runs.map(func(run): return run.text))

	func bubble_text() -> String:
		return "".join(screen().board.bubble_block.runs.map(func(run): return run.text))

	func pose(sprite: Rr3CelSprite) -> Vector3i:
		return Vector3i(sprite.cel, int(sprite.position.x), int(sprite.position.y))

	func _module() -> TlcShellModule:
		return module

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	var counter = ErrorCounter.new()
	OS.add_logger(counter)
	_test_layout(runner)
	_test_question(runner)
	_test_host_line(runner)
	_test_input(runner)
	_test_right(runner)
	_test_wrong(runner)
	_test_reveal(runner)
	_test_voice_off(runner)
	_test_new_story(runner)
	_test_locks_and_exits(runner)
	_test_instruction_and_options(runner)
	await runner.get_tree().process_frame
	OS.remove_logger(counter)
	var errors = counter.messages.filter(func(message): return not message.begins_with("FAIL: "))
	runner.assert_true(errors.is_empty(), "Sneak Peek logs no errors " + str(errors))

func _start(runner: Node, level: int = 0, rounds: int = 0, instructions_seen: bool = true, voice: bool = true) -> Harness:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var session = Rr3Session.load_from(SAVE_DIRECTORY)
	session.create_profile(PROFILE_NAME)
	session.set_active_profile(PROFILE_NAME)
	session.set_level(PROFILE_NAME, PEEK, level)
	session.set_round_count(PROFILE_NAME, PEEK, rounds)
	session.set_voice_enabled(voice)
	if instructions_seen:
		session.set_level_instruction_mask(PROFILE_NAME, ALL_INSTRUCTIONS_SEEN)
		session.set_second_instruction_mask(PROFILE_NAME, ALL_INSTRUCTIONS_SEEN)
	session.save()
	var harness = Harness.new()
	harness.attach(runner, "rr3", ShellTestSupport.SharedPacks.open_path(PACK_PATH), SAVE_DIRECTORY)
	harness.module = Rr3Module.new()
	harness.start_module()
	harness.module.stage.random.seed = SEED
	harness.host.sound.finished.connect(harness.record)
	harness.module.show_peek_board()
	harness.step_until(func(): return harness.screen() != null, STEP_LIMIT)
	return harness

func _test_layout(runner: Node) -> void:
	var harness = _start(runner, 1, 3)
	var screen = harness.screen()
	var board = screen.board
	runner.assert_true(screen.stage.palette_key == Rr3Assets.SNEAK_PEEK_PALETTE, "the board palette is set")
	var picture = board.get_child(0) as Rr3CelSprite
	runner.assert_true(picture.sheet.key == Rr3Assets.SNEAK_PEEK_BOARD and Vector2i(picture.position) == Rr3Assets.SNEAK_PEEK_BOARD_POSITION, "the board picture is placed")
	runner.assert_true(harness.pose(screen.hosts.left) == Rr3Assets.SNEAK_PEEK_LEFT_REST and harness.pose(screen.hosts.right) == Rr3Assets.SNEAK_PEEK_RIGHT_REST, "both hosts rest")
	runner.assert_true(screen.frame.tokens.size() == 3 and screen.frame.digit.cel == Rr3Assets.ACTIVITY_LEVEL_DIGIT_FIRST_CEL + 1, "stored tokens and the level digit show")
	harness.stop()

func _test_question(runner: Node) -> void:
	var harness = _start(runner)
	harness.waiting()
	var screen = harness.screen()
	var board = screen.board
	runner.assert_true(board.story_fill.visible and board.story_fill.rect == Rr3Assets.SNEAK_PEEK_STORY_RECT and board.story_fill.ink == Rr3Assets.SNEAK_PEEK_STORY_FILL_INK, "the story area is filled")
	var half_line = harness.pack.font(Rr3Assets.FONT).line_height() / 2
	var regions = board.choice_regions
	runner.assert_true(regions.size() == 3 and regions[0].position == Rr3Assets.SNEAK_PEEK_CHOICE_ORIGIN, "three sentences start at the origin")
	for ii in regions.size():
		runner.assert_true(regions[ii].size == Vector2i(Rr3Assets.SNEAK_PEEK_CHOICE_WIDTH, board.choice_blocks[ii].text_size().y) and screen.hotspots.spot_rect(Rr3SneakPeekScreen.CHOICE_SPOT_PREFIX + str(ii)) == regions[ii], "a region matches its text block")
	runner.assert_true(regions[1].position.y == regions[0].end.y + half_line and regions[2].position.y == regions[1].end.y + half_line, "sentences have half-height gaps")
	runner.assert_true(board.highlight.visible and board.highlight.rect == board.highlight_rect(0) and board.choice_blocks[0].runs[0].ink == Rr3Assets.SNEAK_PEEK_HIGHLIGHT_INKS[1], "the first sentence is highlighted")
	runner.assert_true(screen.frame.prompt_index == Rr3Assets.SNEAK_PEEK_PROMPT_CHOOSE, "the choose prompt shows with no points")
	var parts = screen.rules.order_parts()
	runner.assert_true(harness.plate_text() == harness.wording("peek_find_order", parts), "the plate names the part order " + harness.plate_text())
	var wanted = [harness.line(Rr3Assets.SNEAK_PEEK_FIND_ORDER_VOICE)]
	for part in parts:
		wanted.append(harness.line(Rr3Assets.SNEAK_PEEK_PROMPT_PART_VOICES[part]))
	runner.assert_true(harness.played == wanted, "the first question reads the order " + str(harness.played))
	runner.assert_true(screen.hosts.left_standing and screen.hosts.left.cel == 9, "the left host stands after talking")
	harness.answer(true)
	harness.step_until(func(): return screen.rules.question_index == 1, STEP_LIMIT)
	harness.played.clear()
	harness.waiting()
	runner.assert_true(not harness.played.has(harness.line(Rr3Assets.SNEAK_PEEK_FIND_ORDER_VOICE)) and harness.played.has(harness.line(Rr3Assets.SNEAK_PEEK_PROMPT_PART_VOICES[0])), "later questions skip the opening line")
	for ii in 3:
		harness.answer(true)
		harness.step_until(func(): return screen.rules.question_index == ii + 2, STEP_LIMIT)
	harness.played.clear()
	harness.waiting()
	runner.assert_true(harness.plate_text() == harness.wording("peek_finish_story") and harness.played == [harness.line(Rr3Assets.SNEAK_PEEK_FINISH_VOICE)], "the last question asks for the ending")
	harness.stop()

func _test_host_line(runner: Node) -> void:
	for skip in ["enter", "space", "click"]:
		var harness = _start(runner)
		harness.finishes_sounds = false
		harness.wait_phase(Rr3SneakPeekScreen.Phase.LINE)
		var screen = harness.screen()
		match skip:
			"enter":
				harness.press(KEY_ENTER)
			"space":
				harness.press(KEY_SPACE)
			"click":
				harness.click_choice(1)
		harness.step(2)
		runner.assert_true(screen.phase == Rr3SneakPeekScreen.Phase.WAITING and not screen.hosts.left_standing and harness.pose(screen.hosts.left) == Rr3Assets.SNEAK_PEEK_LEFT_REST, skip + " skips the host line")
		runner.assert_true(screen.rules.wrong_tries == 0 and screen.rules.focus == 0, skip + " chooses nothing")
		harness.stop()

func _test_input(runner: Node) -> void:
	var harness = _start(runner)
	harness.waiting()
	var screen = harness.screen()
	harness.press(KEY_UP)
	runner.assert_true(screen.rules.focus == 2 and screen.board.highlight.rect == screen.board.highlight_rect(2), "up wraps to the last sentence")
	harness.press(KEY_DOWN)
	harness.press(KEY_DOWN)
	runner.assert_true(screen.rules.focus == 1 and screen.board.highlight.rect == screen.board.highlight_rect(1), "down moves the highlight")
	for keycode in [KEY_LEFT, KEY_RIGHT, KEY_SPACE, KEY_A, KEY_1, KEY_F1]:
		harness.press(keycode)
	runner.assert_true(screen.phase == Rr3SneakPeekScreen.Phase.WAITING and screen.rules.focus == 1, "other keys do nothing")
	harness.played.clear()
	harness.click_rect(Rect2i(Rr3Assets.SNEAK_PEEK_PLATE_TEXT_RECT.end - Vector2i(4, 4), Vector2i(2, 2)))
	harness.waiting()
	harness.step(3)
	harness.waiting()
	runner.assert_true(harness.played.has(harness.line(Rr3Assets.SNEAK_PEEK_FIND_ORDER_VOICE)), "the plate replays the question " + str(harness.played))
	harness.finishes_sounds = false
	harness.click_rect(Rect2i(Rr3Assets.SNEAK_PEEK_PLATE_TEXT_RECT.end - Vector2i(4, 4), Vector2i(2, 2)))
	harness.step(2)
	harness.press(KEY_DOWN)
	harness.step(2)
	runner.assert_true(screen.phase == Rr3SneakPeekScreen.Phase.WAITING and screen.rules.focus == 1 and not harness.host.sound.is_playing(), "input stops the replay and is dropped")
	harness.finishes_sounds = true
	var expected = screen.rules.correct_position == 1
	harness.played.clear()
	harness.press(KEY_ENTER)
	harness.step(2)
	runner.assert_true(harness.played.has(harness.effect(Rr3Assets.SNEAK_PEEK_EFFECT_CHOSEN)) and screen.rules.wrong_tries == (0 if expected else 1), "Enter answers the focused sentence")
	harness.stop()

func _test_right(runner: Node) -> void:
	var harness = _start(runner)
	var screen: Rr3SneakPeekScreen = null
	for wrong_tries in Rr3SneakPeekRules.TRY_LIMIT:
		harness.waiting()
		screen = harness.screen()
		for ii in wrong_tries:
			harness.answer(false)
			harness.close_feedback()
		harness.waiting()
		var before = screen.rules.points
		var earned = Rr3SneakPeekRules.POINTS_BY_WRONG_TRIES[wrong_tries]
		var clip = Rr3Assets.peek_sentence_voice(screen.rules.level, screen.rules.story_index, screen.rules.question_index)
		var question = screen.rules.question_index
		harness.played.clear()
		harness.played_ticks.clear()
		harness.answer(true)
		harness.step_until(func(): return screen.rules.question_index > question, STEP_LIMIT)
		var point = harness.effect(Rr3Assets.ACTIVITY_POINT_BANK_INDEX)
		var ticks = []
		for ii in harness.played.size():
			if harness.played[ii] == point:
				ticks.append(harness.played_ticks[ii])
		runner.assert_true(harness.played.has(clip), "the right sentence is read")
		runner.assert_true(screen.rules.points == before + earned and ticks.size() == earned and screen.frame.meter_pieces.size() == screen.rules.points, "points follow the tries")
		runner.assert_true(earned < 2 or ticks[1] - ticks[0] >= 5, "each point waits")
		runner.assert_true(harness.pose(screen.hosts.left).x != 9 or screen.rules.question_index > question, "the left host leaves")
	harness.stop()

func _test_wrong(runner: Node) -> void:
	var harness = _start(runner)
	harness.waiting()
	var screen = harness.screen()
	var chosen = harness.wrong_position()
	var parts = screen.rules.choices[chosen].parts
	harness.played.clear()
	harness.answer(false)
	harness.wait_phase(Rr3SneakPeekScreen.Phase.FEEDBACK)
	var board = screen.board
	runner.assert_true(harness.pose(screen.hosts.left) == Rr3Assets.SNEAK_PEEK_LEFT_LEAVE.back(), "the left host leaves before the feedback")
	runner.assert_true(screen.hosts.right_standing and harness.pose(screen.hosts.right) == Rr3Assets.SNEAK_PEEK_RIGHT_STANDING, "the right host appears")
	runner.assert_true(board.bubble.visible and Vector2i(board.bubble.position) == Rr3Assets.SNEAK_PEEK_BUBBLE_POSITION and not board.plate.visible, "the bubble replaces the plate")
	runner.assert_true(harness.bubble_text() == harness.wording("peek_chosen_order", parts), "the bubble names the chosen order")
	var wanted = [harness.line(Rr3Assets.SNEAK_PEEK_FEEDBACK_VOICES[Rr3SneakPeekRules.Feedback.CHOSEN_ORDER])]
	for part in parts:
		wanted.append(harness.line(Rr3Assets.SNEAK_PEEK_FEEDBACK_PART_VOICES[part]))
	runner.assert_true(harness.played.slice(harness.played.size() - wanted.size()) == wanted, "the feedback is read")
	runner.assert_true(screen.frame.prompt_index == Rr3Assets.ACTIVITY_PROMPT_TRY_AGAIN, "the try again prompt shows")
	harness.played.clear()
	harness.click(Vector2(250, 100))
	harness.waiting()
	runner.assert_true(not board.bubble.visible and board.plate.visible and harness.pose(screen.hosts.right) == Rr3Assets.SNEAK_PEEK_RIGHT_REST, "a click closes the feedback")
	runner.assert_true(screen.frame.prompt_index == Rr3Assets.SNEAK_PEEK_PROMPT_CHOOSE, "the choose prompt returns")
	runner.assert_true(screen.rules.focus == chosen and board.highlight.rect == board.highlight_rect(chosen) and harness.played.has(harness.line(Rr3Assets.SNEAK_PEEK_PROMPT_PART_VOICES[0])), "the question returns with focus kept and its voices")
	harness.stop()

func _test_reveal(runner: Node) -> void:
	var harness = _start(runner)
	for ii in Rr3SneakPeekRules.TRY_LIMIT - 1:
		harness.answer(false)
		harness.close_feedback()
	harness.answer(false)
	harness.wait_phase(Rr3SneakPeekScreen.Phase.FEEDBACK)
	var screen = harness.screen()
	var board = screen.board
	var correct = screen.rules.correct_position
	runner.assert_true(board.reveal_fill.visible and board.reveal_fill.ink == Rr3Assets.SNEAK_PEEK_REVEAL_FILL_INK and board.reveal_fill.rect == board.highlight_rect(correct), "the correct sentence is filled")
	runner.assert_true(board.choice_blocks[correct].runs[0].ink == Rr3Assets.SNEAK_PEEK_REVEAL_TEXT_INK and not board.highlight.visible, "the highlight gives way to the reveal")
	runner.assert_true(screen.frame.prompt_index == Rr3Assets.ACTIVITY_PROMPT_GO_ON and screen.rules.points == 0 and harness.bubble_text() == harness.wording("peek_correct_order", screen.rules.order_parts()), "no points and go on")
	harness.press(KEY_ENTER)
	harness.step_until(func(): return screen.rules.question_index == 1, STEP_LIMIT)
	harness.waiting()
	runner.assert_true(screen.rules.question_index == 1 and not board.reveal_fill.visible, "the next question follows")
	harness.stop()

func _test_voice_off(runner: Node) -> void:
	var harness = _start(runner, 0, 0, true, false)
	harness.waiting()
	harness.step(2)
	var screen = harness.screen()
	runner.assert_true(harness.played == [harness.effect(Rr3Assets.SNEAK_PEEK_EFFECT_QUESTION)] and harness.pose(screen.hosts.left) == Rr3Assets.SNEAK_PEEK_LEFT_REST, "voice off plays the effect only")
	harness.played.clear()
	harness.answer(false)
	harness.wait_phase(Rr3SneakPeekScreen.Phase.FEEDBACK)
	harness.step(2)
	runner.assert_true(harness.played.has(harness.effect(Rr3Assets.SNEAK_PEEK_EFFECT_FEEDBACK)) and harness.pose(screen.hosts.right) == Rr3Assets.SNEAK_PEEK_RIGHT_REST and screen.board.bubble.visible, "voice off feedback has no host")
	harness.stop()

func _test_new_story(runner: Node) -> void:
	var harness = _start(runner, 0, 0, true, false)
	harness.module.session.set_second_instruction_mask(PROFILE_NAME, 0)
	var screen = harness.screen()
	for ii in Rr3SneakPeekRules.QUESTION_COUNT:
		harness.fail_question()
	runner.assert_true(harness.step_until(func(): return harness.module.flow.top_screen() is Rr3InstructionDialog, STEP_LIMIT) >= 0, "a short story shows the second instruction")
	harness.played.clear()
	harness.played_ticks.clear()
	harness.press(KEY_ENTER)
	harness.step_until(func(): return screen.board.card != null, STEP_LIMIT)
	var started = harness.host.clock.tick_count
	harness.step_until(func(): return screen.board.card == null, STEP_LIMIT)
	var shown = harness.host.clock.tick_count - started
	runner.assert_true(shown >= Rr3Assets.SNEAK_PEEK_CARD_RISE_TICKS + Rr3Assets.SNEAK_PEEK_CARD_WAIT_TICKS - 2, "the card rises and waits " + str(shown))
	runner.assert_true(harness.played.has(harness.effect(Rr3Assets.SNEAK_PEEK_EFFECT_CARD)), "the card has its effect")
	harness.waiting()
	runner.assert_true(screen.stories_started == 2 and screen.rules.points == 0 and screen.rules.question_index == 0, "a new story starts from no points")
	for ii in Rr3SneakPeekRules.QUESTION_COUNT:
		harness.fail_question()
	runner.assert_true(harness.step_until(func(): return screen.board.card != null, STEP_LIMIT) >= 0 and not harness.module.flow.top_screen() is Rr3InstructionDialog, "the second instruction shows once")
	harness.stop()

func _test_locks_and_exits(runner: Node) -> void:
	var harness = _start(runner)
	harness.step_until(func(): return harness.screen().hosts.left.cel == 7, STEP_LIMIT)
	var screen = harness.screen()
	harness.click_choice(1)
	harness.press(KEY_DOWN)
	harness.press(KEY_ENTER)
	harness.click_rect(Rr3Assets.ACTIVITY_OPTIONS_BUTTON_RECT)
	runner.assert_true(screen.rules.focus == 0 and screen.rules.wrong_tries == 0 and harness.module.flow.top_screen() == screen, "input while the host appears changes nothing")
	harness.stop()
	for state in ["line", "waiting", "feedback", "card"]:
		for leave in ["escape", "back region"]:
			harness = _start(runner)
			_reach(harness, state)
			if leave == "escape":
				harness.press(KEY_ESCAPE)
			else:
				harness.click_rect(Rr3Assets.ACTIVITY_BACK_RECT)
			runner.assert_true(harness.step_until(func(): return harness.module.flow.base_screen() is Rr3MainMenuScreen, STEP_LIMIT) >= 0, leave + " leaves from the " + state)
			harness.stop()

func _reach(harness: Harness, state: String) -> void:
	match state:
		"line":
			harness.finishes_sounds = false
			harness.wait_phase(Rr3SneakPeekScreen.Phase.LINE)
		"waiting":
			harness.waiting()
		"feedback":
			harness.answer(false)
			harness.wait_phase(Rr3SneakPeekScreen.Phase.FEEDBACK)
		"card":
			for ii in Rr3SneakPeekRules.QUESTION_COUNT:
				harness.fail_question()
			var screen = harness.screen()
			harness.step_until(func(): return screen.board.card != null, STEP_LIMIT)

func _test_instruction_and_options(runner: Node) -> void:
	var harness = _start(runner, 0, 3, false)
	runner.assert_true(harness.step_until(func(): return harness.module.flow.top_screen() is Rr3InstructionDialog, STEP_LIMIT) >= 0 and harness.screen().rules.story == null, "the level instruction opens the story")
	harness.press(KEY_ENTER)
	harness.waiting()
	var screen = harness.screen()
	harness.click_rect(Rr3Assets.ACTIVITY_OPTIONS_BUTTON_RECT)
	runner.assert_true(harness.module.flow.top_screen() is Rr3OptionsScreen, "the options button opens the overlay")
	harness.press(KEY_ESCAPE)
	harness.step(2)
	harness.module.session.set_level_instruction_mask(PROFILE_NAME, ALL_INSTRUCTIONS_SEEN)
	harness.module.open_level_picker(PEEK)
	var dialog = harness.module.flow.top_screen() as TlcFormDialog
	harness.click_rect(dialog.hotspots.spot_rect("radio:%s:2" % Rr3LevelDialogs.LEVEL_GROUP))
	harness.click_rect(dialog.hotspots.spot_rect(dialog.button_spot(Rr3LevelDialogs.DONE)))
	var previous = screen.get_instance_id()
	harness.step_until(func(): return harness.screen() != null and harness.screen().get_instance_id() != previous, STEP_LIMIT)
	harness.played.clear()
	harness.waiting()
	var restarted = harness.screen()
	runner.assert_true(restarted.restarted and restarted.rules.level == 2 and restarted.frame.tokens.is_empty() and restarted.board.card == null and restarted.stories_started == 1, "a level change restarts on the board with no rounds")
	runner.assert_true(not harness.played.has(harness.line(Rr3Assets.SNEAK_PEEK_FIND_ORDER_VOICE)), "a restart skips the opening line")
	harness.stop()
