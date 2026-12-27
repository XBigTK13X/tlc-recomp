extends RefCounted

const Rr1TestSupport = preload("res://testing/suites/rr1_test_support.gd")
const ErrorCounter = preload("res://testing/suites/error_counter.gd")
const LABEL_INTRO_SCREEN = "res://game/rr1/label/label_intro_screen.gd"
const LABEL_SCREEN = "res://game/rr1/label/label_screen.gd"
const STEP_LIMIT = 900
const DEMO_STEP_LIMIT = 3000
const PROFILE = Rr1TestSupport.PANEL_TEST_PROFILE
const MAT_POINT = Vector2(460, 90)
const DOG_POINT = Vector2(430, 260)
const PLAY_BUTTON_POINT = Vector2(440, 362)

func run(runner: Node) -> void:
	if Rr1TestSupport.EngineTestSupport.retail_pack() == null:
		return
	var counter = ErrorCounter.new()
	OS.add_logger(counter)
	_test_demo_first_visit_only(runner)
	_test_demo_skip_and_higher_level(runner)
	_test_round(runner, 1)
	_test_round(runner, 4)
	_test_wrong_letters(runner)
	_test_help_dog_mat_escape(runner)
	OS.remove_logger(counter)
	var errors = counter.messages.filter(func(message): return not message.begins_with("FAIL: "))
	runner.assert_true(errors.is_empty(), "Label logs no errors " + str(errors))

func _start(runner: Node, save_name: String, level: int, demo_seen: bool):
	var harness = Rr1TestSupport.start(runner, save_name, [PROFILE])
	harness.module.session.set_active_profile(PROFILE)
	harness.module.session.set_level(PROFILE, "label", level)
	harness.module.session.hub_greeted = true
	harness.module.session.label_demo_seen = demo_seen
	harness.goto_activity("label")
	return harness

func _wait_accepting(harness) -> bool:
	return harness.step_until(func(): return harness.base_script() == LABEL_SCREEN and harness.base().is_accepting(), STEP_LIMIT) >= 0

func _start_play(runner: Node, save_name: String, level: int):
	var harness = _start(runner, save_name, level, true)
	_wait_accepting(harness)
	return harness

func _slot_point(word_index: int, letter_index: int) -> Vector2:
	return Vector2(LabelBoard.slot_rect(word_index, letter_index).get_center())

func _can_point(can_index: int) -> Vector2:
	return Vector2(LabelBoard.can_rect(can_index).get_center())

func _can_with(screen, letter: String) -> int:
	for can_index in screen.board.can_count():
		if screen.board.can_text(can_index) == letter:
			return can_index
	return -1

func _test_demo_first_visit_only(runner: Node) -> void:
	var harness = _start(runner, "label_demo", 1, false)
	var intro = harness.base()
	runner.assert_true(harness.base_script() == LABEL_INTRO_SCREEN and harness.module.stage.palette_key == Rr1Assets.LABEL_PALETTE and harness.module.stage.background_key == Rr1Assets.LABEL_BACKGROUND, "the first Label visit at level 1 opens the demo on palette and background 5000")
	runner.assert_true(intro.rules != null and intro.board.can_count() == LabelRules.SMALL_CAN_COUNT and intro.play_button.base_position == Rr1Assets.DEMO_PLAY_GAME_BUTTON_POSITION, "the demo shows five cans and the Play Game button")
	var demo_letter = intro.board.can_text(Rr1Assets.LABEL_DEMO_HELD_CAN)
	var painted = harness.step_until(func(): return harness.base() != intro or intro.board.crate_letter_label(Rr1Assets.LABEL_DEMO_SLOT.x, Rr1Assets.LABEL_DEMO_SLOT.y).text == demo_letter, DEMO_STEP_LIMIT) >= 0
	runner.assert_true(painted and harness.base() == intro and intro.board.can_text(Rr1Assets.LABEL_DEMO_HELD_CAN) == LabelRules.EMPTY_CAN, "the demo takes can 2 and paints its letter into word 1")
	var demo_lines = harness.sounds.filter(func(key): return Rr1Assets.LABEL_DEMO_LINES.has(key))
	runner.assert_true(Rr1Assets.LABEL_ENTRY_LINES.has(harness.sounds[0]) and harness.sounds[1] == Rr1Assets.LABEL_ENTRY_FOLLOW_UP_LINE and demo_lines.size() == 7, "the demo plays the entry lines, then its script lines " + str(harness.sounds.slice(0, 4)))
	harness.sounds.clear()
	var played = _wait_accepting(harness)
	var play = harness.base()
	runner.assert_true(played and play.entered_from_demo and Rr1Assets.LABEL_DEMO_LINES.slice(10).all(func(key): return harness.sounds.has(key)), "the demo ends with the dog lines and goes to play")
	runner.assert_true(not harness.sounds.has(Rr1Assets.LABEL_LEVEL_INSTRUCTIONS[0]) and harness.sounds.any(func(key): return Rr1Assets.LABEL_ROUND_START_LINES.has(key)), "play after the demo skips the instructions and introduces the words")
	harness.press(KEY_ESCAPE)
	harness.step()
	runner.assert_true(harness.base_script() == Rr1TestSupport.STATION_HUB_SCREEN, "Escape in Label returns to the hub")
	harness.sounds.clear()
	harness.goto_activity("label")
	runner.assert_true(harness.base_script() == LABEL_SCREEN and harness.base().entered_from_hub, "the second visit skips the demo")
	_wait_accepting(harness)
	runner.assert_true(Rr1Assets.LABEL_ENTRY_LINES.has(harness.sounds[0]) and harness.sounds[1] == Rr1Assets.LABEL_ENTRY_FOLLOW_UP_LINE and harness.sounds.has(Rr1Assets.LABEL_ROUND_MARKER_SOUND) and harness.sounds.has(Rr1Assets.LABEL_LEVEL_INSTRUCTIONS[0]) and Rr1Assets.LABEL_LEVEL_HINTS[0].all(func(key): return harness.sounds.has(key)), "a visit from the hub plays the entry lines, the round marker, the instructions, and the hint lines " + str(harness.sounds))
	harness.stop()

func _test_demo_skip_and_higher_level(runner: Node) -> void:
	for input in ["button", "escape"]:
		var harness = _start(runner, "label_skip", 1, false)
		harness.step(3)
		if input == "button":
			harness.click(PLAY_BUTTON_POINT)
		else:
			harness.press(KEY_ESCAPE)
		harness.step()
		runner.assert_true(harness.base_script() == LABEL_SCREEN and harness.base().entered_from_demo, "the demo " + input + " skips to play")
		harness.stop()
	var harness = _start(runner, "label_level_two", 2, false)
	runner.assert_true(harness.base_script() == LABEL_SCREEN and harness.module.session.label_demo_seen, "a first visit at level 2 goes straight to play and marks the demo seen")
	harness.stop()

func _test_round(runner: Node, level: int) -> void:
	var harness = _start_play(runner, "label_round_" + str(level), level)
	var screen = harness.base()
	var rules: LabelRules = screen.rules
	var expected_cans = LabelRules.can_count_for(level)
	var placed = range(expected_cans).all(func(can_index): return screen.board.can(can_index).base_position == Vector2i(Rr1Assets.LABEL_PAINT_CAN_X[can_index], Rr1Assets.LABEL_PAINT_CAN_Y) and screen.board.can(can_index).track_index == rules.paint_color and screen.hotspots.is_enabled(screen.can_spot(can_index)))
	var unused_off = range(expected_cans, LabelRules.LARGE_CAN_COUNT).all(func(can_index): return not screen.hotspots.is_enabled(screen.can_spot(can_index)))
	runner.assert_true(screen.board.can_count() == expected_cans and placed and unused_off, "level " + str(level) + " shows " + str(expected_cans) + " cans in the paint color at their positions")
	var crates_ready = range(LabelRules.WORD_COUNT).all(func(word_index): return screen.board.crate(word_index).state == TlcActor.ActorState.HELD and screen.board.picture(word_index).is_active() and screen.board.picture(word_index).base_position == LabelBoard.picture_position(word_index))
	runner.assert_true(crates_ready and screen.board.crate_text(0).contains(LabelRules.BLANK_TEXT), "level " + str(level) + " crates hold with their letters and the pictures show")
	var rabbit_problems: Array = []
	var slot_first = level == 1
	var start_round = screen.round_count
	for slot in rules.open_slots():
		var letter = rules.answer(slot.x, slot.y)
		var can_index = _can_with(screen, letter)
		if can_index < 0:
			rabbit_problems.append("no can for " + str(slot))
			break
		if slot_first:
			harness.click(_slot_point(slot.x, slot.y))
			if screen.board.cursor.base_position != LabelBoard.cursor_position(slot.x, slot.y) or not screen.board.is_crate_highlighted(slot.x):
				rabbit_problems.append("cursor " + str(slot))
			harness.click(_can_point(can_index))
		else:
			harness.click(_can_point(can_index))
			if not _wait_accepting(harness) or screen.held_can != can_index:
				rabbit_problems.append("hold " + str(can_index))
				break
			if screen.rabbit.standing.base_position.x != Rr1Assets.LABEL_RABBIT_X[can_index] or screen.rabbit.dog.base_position.x != Rr1Assets.LABEL_RABBIT_X[can_index] + Rr1Assets.LABEL_DOG_RABBIT_OFFSET:
				rabbit_problems.append("can " + str(can_index) + " Rabbit x " + str(screen.rabbit.standing.base_position.x))
			if screen.board.can_text(can_index) != LabelRules.EMPTY_CAN:
				rabbit_problems.append("can " + str(can_index) + " still full")
			harness.click(_slot_point(slot.x, slot.y))
		var done = harness.step_until(func(): return screen.celebration != null or (screen.is_accepting() and screen.held_can == LabelRules.NONE), STEP_LIMIT) >= 0
		if not done:
			rabbit_problems.append("paint " + str(slot))
			break
		if screen.celebration == null and screen.board.crate_letter_label(slot.x, slot.y).text != letter:
			rabbit_problems.append("letter " + str(slot))
		if slot_first and screen.celebration == null and screen.rabbit.carry.drawn_cels.back().position.x != Rr1Assets.LABEL_RABBIT_X[LabelRules.LARGE_CAN_COUNT - 1]:
			rabbit_problems.append("Rabbit did not return home")
	runner.assert_true(rabbit_problems.is_empty(), "level " + str(level) + " fills every blank through the slot and can hotspots with the Rabbit at the can's column " + str(rabbit_problems))
	var celebrated = harness.step_until(func(): return screen.celebration != null or screen.round_count > start_round, STEP_LIMIT) >= 0
	var is_long = level == LabelRules.ALL_BLANKS_LEVEL
	var expected_position = LabelBoard.can_position(Rr1Assets.LABEL_LONG_CELEBRATION_CAN if is_long else Rr1Assets.LABEL_SHORT_CELEBRATION_CAN)
	runner.assert_true(celebrated and screen.celebration != null and screen.celebration.sheet.key == Rr1Assets.label_celebration(rules.paint_color, is_long) and screen.celebration.base_position == expected_position and screen.board.can_count() == 0, "level " + str(level) + " celebrates with its paint color at " + str(expected_position))
	runner.assert_true(harness.sounds.any(func(key): return Rr1Assets.LABEL_ROUND_PRAISE.has(key)) and harness.sounds.has(Rr1Assets.LABEL_CELEBRATION_LONG_SOUND if is_long else Rr1Assets.LABEL_CELEBRATION_SHORT_SOUND), "level " + str(level) + " plays praise and the celebration sound")
	harness.sounds.clear()
	var fresh = _wait_accepting(harness) and screen.round_count == start_round + 1
	runner.assert_true(fresh and screen.rules != rules and screen.board.can_count() == expected_cans and not harness.sounds.has(Rr1Assets.LABEL_LEVEL_INSTRUCTIONS[level - 1]) and harness.sounds.has(Rr1Assets.LABEL_ROUND_MARKER_SOUND), "level " + str(level) + " deals a new round without the instructions")
	harness.stop()

func _test_wrong_letters(runner: Node) -> void:
	var harness = _start_play(runner, "label_wrong", 1)
	var screen = harness.base()
	var rules: LabelRules = screen.rules
	var distractor_can = _can_with(screen, rules.distractors[0])
	harness.sounds.clear()
	harness.click(_slot_point(0, 0))
	harness.click(_can_point(distractor_can))
	var painted_wrong = harness.step_until(func(): return screen.play_state == screen.PlayState.CHECKING, STEP_LIMIT) >= 0
	var shown = screen.board.crate_letter_label(0, 0).text
	var returned = harness.step_until(func(): return screen.is_accepting(), STEP_LIMIT)
	runner.assert_true(painted_wrong and shown == rules.distractors[0] and returned >= screen.WRONG_LETTER_TICKS - 1 and screen.board.crate_letter_label(0, 0).text == LabelRules.BLANK_TEXT and screen.board.can_text(distractor_can) == rules.distractors[0], "a wrong letter is painted, then after 1000 ms the slot clears and the letter returns to its can")
	runner.assert_true(harness.sounds.any(func(key): return Rr1Assets.LABEL_WRONG_LETTER_LINES.has(key)) and not harness.sounds.has(Rr1Assets.LABEL_SAME_CRATE_LINE) and not screen.board.crate_highlight.is_active(), "the first wrong letter plays a retry line and clears the highlight")
	harness.click(_slot_point(0, 0))
	harness.click(_can_point(distractor_can))
	_wait_accepting(harness)
	runner.assert_true(harness.sounds.has(Rr1Assets.LABEL_SAME_CRATE_LINE), "a second wrong letter on the same crate plays the same-crate line")
	harness.stop()

func _test_help_dog_mat_escape(runner: Node) -> void:
	var harness = _start_play(runner, "label_help", 1)
	var screen = harness.base()
	harness.click(DOG_POINT)
	harness.press(KEY_F1)
	_wait_accepting(harness)
	harness.step(2)
	runner.assert_true(screen.is_accepting() and screen.board.lit_can < 0, "help asked for while the dog talks is dropped")
	harness.sounds.clear()
	harness.press(KEY_F1)
	harness.step()
	var lit = screen.board.lit_can
	runner.assert_true(screen.focused_word == 0 and screen.focused_letter == 0 and lit >= 0 and screen.board.can_text(lit) == screen.rules.answer(0, 0) and screen.board.can_label(lit).ink == Rr1Assets.LABEL_HINT_CAN_INK, "help focuses the first open slot and lights the can holding its answer")
	_wait_accepting(harness)
	runner.assert_true(harness.sounds.has(Rr1Assets.LABEL_HIGHLIGHT_SOUND) and not harness.sounds.has(Rr1Assets.LABEL_LEVEL_HINTS[0][0]) and Rr1Assets.LABEL_LEVEL_HINTS[0].slice(1).all(func(key): return harness.sounds.has(key)), "help moves the highlight with its sound, which blocks the first hint line as in retail, then the dog says the rest " + str(harness.sounds))
	harness.sounds.clear()
	harness.click(DOG_POINT)
	runner.assert_true(screen.play_state == screen.PlayState.TALKING and screen.rabbit.dog.is_active(), "clicking the dog shows the dog talking")
	_wait_accepting(harness)
	runner.assert_true(Rr1Assets.LABEL_LEVEL_HINTS[0].all(func(key): return harness.sounds.has(key)) and not screen.rabbit.dog.is_active(), "the dog says the hint lines and hides")
	harness.click(MAT_POINT)
	var panel = harness.panel()
	runner.assert_true(panel != null and panel.context == "label", "Mat opens the Control Panel on the Label page")
	panel.close_panel()
	harness.step_until(func(): return harness.panel() == null, STEP_LIMIT)
	harness.module.session.set_level(PROFILE, "label", 3)
	harness.sounds.clear()
	var redealt = harness.step_until(func(): return screen.rules.level == 3 and screen.is_accepting(), STEP_LIMIT) >= 0
	runner.assert_true(redealt and harness.sounds.has(Rr1Assets.LABEL_LEVEL_INSTRUCTIONS[2]) and screen.rules.is_blank(0, 1), "a level change deals a level 3 round with its instructions")
	harness.press(KEY_ESCAPE)
	harness.step()
	runner.assert_true(harness.base_script() == Rr1TestSupport.STATION_HUB_SCREEN, "Escape returns to the Station Hub")
	harness.stop()
