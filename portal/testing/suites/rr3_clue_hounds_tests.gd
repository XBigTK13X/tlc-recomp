extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const ErrorCounter = preload("res://testing/suites/error_counter.gd")
const PACK_PATH = "res://retail/rr3.tlczip"
const SAVE_DIRECTORY = "user://test_rr3_clue_hounds/"
const PROFILE_NAME = "Amy"
const CLUE = "clue_hounds"
const ALL_INSTRUCTIONS_SEEN = 0xFFFFF
const STEP_LIMIT = 800
const SEED = 11

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: Rr3Module
	var played: Array = []
	var played_ticks: Array = []

	func movies() -> Rr3ClueHoundsMovies:
		return module.flow.base_screen() as Rr3ClueHoundsMovies

	func screen() -> Rr3ClueHoundsScreen:
		return module.flow.base_screen() as Rr3ClueHoundsScreen

	func record(key: String) -> void:
		played.append(key)
		played_ticks.append(host.clock.tick_count)

	func wait_phase(phase: Rr3ClueHoundsScreen.Phase) -> bool:
		return step_until(func(): return screen() != null and screen().phase == phase, STEP_LIMIT) >= 0

	func waiting() -> bool:
		return wait_phase(Rr3ClueHoundsScreen.Phase.WAITING)

	func click_rect(rect: Rect2i) -> void:
		click(Vector2(rect.get_center()))

	func click_word(word: int) -> void:
		click_rect(screen().board.story_text.regions[word])

	func done() -> void:
		click_rect(Rr3Assets.CLUE_HOUNDS_BUTTON_RECTS[Rr3Assets.CLUE_HOUNDS_DONE_BUTTON])

	func target_words() -> Array[int]:
		return screen().rules.sentence.group_words(screen().rules.target_group)

	func wrong_word() -> int:
		var other = (screen().rules.target_group + 1) % screen().rules.sentence.group_count()
		return screen().rules.sentence.group_words(other)[0]

	func choose_target() -> void:
		var target = target_words()
		if Rr3ClueHoundsRules.selects_phrases(screen().rules.level):
			click_word(target[0])
			return
		for word in target:
			click_word(word)

	func solve() -> void:
		waiting()
		choose_target()
		done()

	func close_feedback() -> void:
		wait_phase(Rr3ClueHoundsScreen.Phase.FEEDBACK)
		press(KEY_ENTER)

	func fail_sentence() -> void:
		for ii in Rr3ClueHoundsRules.TRY_LIMIT:
			waiting()
			done()
			close_feedback()

	func live_actor(sheet_key: String) -> TlcActor:
		for actor in screen().actors():
			if actor.sheet.key == sheet_key and actor.is_active():
				return actor
		return null

	func feedback_text() -> String:
		return "".join(screen().board.feedback_block.runs.map(func(run): return run.text)).strip_edges()

	func sign_text() -> String:
		return "".join(screen().board.sign_block.runs.map(func(run): return run.text)).strip_edges()

	func wording(string_name: String, values: Array = []) -> String:
		var text = module.words().ui_string(string_name).replace("%d", "%s")
		return module.clean_text(text % values if not values.is_empty() else text)

	func effect(entry: int) -> String:
		return module.bank_sound(Rr3Assets.CLUE_HOUNDS_BOARD_BANK, entry)

	func prompt() -> int:
		return screen().frame.prompt_index

	func button_shown(button: int) -> bool:
		return screen().board.is_button_shown(button)

	func _module() -> TlcShellModule:
		return module

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	var counter = ErrorCounter.new()
	OS.add_logger(counter)
	_test_layout(runner)
	_test_host_line(runner)
	_test_selection(runner)
	_test_reading(runner)
	_test_right(runner)
	_test_wrong(runner)
	_test_word_feedback(runner)
	_test_keys(runner)
	_test_new_story(runner)
	_test_locks_and_exits(runner)
	_test_instruction_and_options(runner)
	await runner.get_tree().process_frame
	OS.remove_logger(counter)
	var errors = counter.messages.filter(func(message): return not message.begins_with("FAIL: "))
	runner.assert_true(errors.is_empty(), "Clue Hounds logs no errors " + str(errors))

func _start(runner: Node, level: int = 0, rounds: int = 0, instructions_seen: bool = true, voice: bool = true) -> Harness:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var session = Rr3Session.load_from(SAVE_DIRECTORY)
	session.create_profile(PROFILE_NAME)
	session.set_active_profile(PROFILE_NAME)
	session.set_level(PROFILE_NAME, CLUE, level)
	session.set_round_count(PROFILE_NAME, CLUE, rounds)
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
	harness.module.restart_activity(CLUE)
	harness.step_until(func(): return harness.screen() != null, STEP_LIMIT)
	return harness

func _test_layout(runner: Node) -> void:
	var harness = _start(runner, 1, 3)
	harness.waiting()
	var screen = harness.screen()
	var board = screen.board
	runner.assert_true(screen.stage.palette_key == Rr3Assets.CLUE_HOUNDS_PALETTE, "the board palette is set")
	runner.assert_true(screen.frame.tokens.size() == 3 and screen.frame.digit.cel == Rr3Assets.ACTIVITY_LEVEL_DIGIT_FIRST_CEL + 1, "stored tokens and the level digit show")
	runner.assert_true(not screen.hosts.right.visible, "the right host starts hidden")
	runner.assert_true(board.paper.visible and board.paper.ink == Rr3Assets.CLUE_HOUNDS_PAPER_INK, "the sentence paints the paper")
	var regions = board.story_text.regions
	var font = harness.pack.font(Rr3Assets.FONT)
	runner.assert_true(regions[0].position == Vector2i(Rr3Assets.CLUE_HOUNDS_TEXT_ORIGIN.x - font.measure(" ") / 2, Rr3Assets.CLUE_HOUNDS_TEXT_ORIGIN.y), "words start at the text origin")
	runner.assert_true(regions.all(func(region): return region.end.x <= Rr3Assets.CLUE_HOUNDS_TEXT_WRAP_X + font.measure(" ")), "words stay before the margin")
	runner.assert_true(harness.button_shown(Rr3Assets.CLUE_HOUNDS_DONE_BUTTON) and harness.button_shown(Rr3Assets.CLUE_HOUNDS_SPEAKER_BUTTON), "Done and speaker are up")
	harness.stop()
	harness = _start(runner, 0, 0, true, false)
	harness.waiting()
	runner.assert_true(not harness.button_shown(Rr3Assets.CLUE_HOUNDS_SPEAKER_BUTTON) and harness.played.has(harness.effect(Rr3Assets.CLUE_HOUNDS_SENTENCE_EFFECT)) and harness.played.has(harness.effect(Rr3Assets.CLUE_HOUNDS_HOST_EFFECT)), "voice off has no speaker and plays effects")
	harness.played.clear()
	harness.click_rect(Rr3Assets.CLUE_HOUNDS_SIGN_REGION)
	runner.assert_true(harness.screen().phase == Rr3ClueHoundsScreen.Phase.WAITING, "voice off makes the sign do nothing")
	harness.done()
	harness.wait_phase(Rr3ClueHoundsScreen.Phase.FEEDBACK)
	var host_index = harness.played.find(harness.effect(Rr3Assets.CLUE_HOUNDS_HOST_EFFECT))
	var bubble_index = harness.played.find(harness.effect(Rr3Assets.CLUE_HOUNDS_BUBBLE_EFFECT))
	runner.assert_true(host_index >= 0 and bubble_index > host_index and harness.played_ticks.back() - harness.played_ticks[harness.played.size() - 1 - (bubble_index - host_index)] >= 5, "voice off sounds the host, then the bubble 500 ms later")
	harness.press(KEY_ENTER)
	harness.waiting()
	harness.module.set_voice(true)
	harness.step(5)
	runner.assert_true(harness.button_shown(Rr3Assets.CLUE_HOUNDS_SPEAKER_BUTTON) and harness.screen().hotspots.has_spot(Rr3ClueHoundsScreen.SPEAKER_SPOT) and harness.played.has(harness.effect(Rr3Assets.CLUE_HOUNDS_BUTTON_EFFECT)), "turning voice on brings the speaker up")
	harness.module.set_voice(false)
	harness.step(6)
	runner.assert_true(not harness.screen().board.buttons[Rr3Assets.CLUE_HOUNDS_SPEAKER_BUTTON].visible and not harness.screen().hotspots.has_spot(Rr3ClueHoundsScreen.SPEAKER_SPOT), "turning voice off takes it away")
	harness.stop()

func _test_host_line(runner: Node) -> void:
	for keycode in [KEY_ENTER, KEY_SPACE]:
		var harness = _start(runner)
		harness.finishes_sounds = false
		harness.wait_phase(Rr3ClueHoundsScreen.Phase.LINE)
		var screen = harness.screen()
		var part = screen.rules.sentence.group_parts[screen.rules.target_group]
		var clip = Rr3Assets.clue_find_voice(part)
		runner.assert_true(harness.host.sound.is_playing_key(clip) and harness.sign_text() == harness.wording("clue_find_part", [screen.words.clue_part_label(part)]), "the left host asks for the target part")
		harness.press(keycode)
		harness.finishes_sounds = true
		harness.waiting()
		runner.assert_true(harness.played.has(clip) and screen.board.sign_sprite != null and not screen.hosts.left.visible, "the line skips, the host leaves, and the sign stays")
		harness.played.clear()
		harness.click_rect(Rr3Assets.CLUE_HOUNDS_SIGN_REGION)
		harness.waiting()
		runner.assert_true(harness.played.has(clip), "a sign click repeats the line")
		harness.stop()

func _test_selection(runner: Node) -> void:
	for level in [0, 2]:
		var harness = _start(runner, level)
		harness.waiting()
		var screen = harness.screen()
		var expected = Rr3Assets.CLUE_HOUNDS_PROMPT_FIND_PHRASE if level == 0 else Rr3Assets.CLUE_HOUNDS_PROMPT_FIND_WORDS
		runner.assert_true(harness.prompt() == expected, "level %d prompt at no points" % level)
		harness.click_word(5)
		var selected: Array = range(screen.rules.selected.size()).filter(func(ii): return screen.rules.selected[ii])
		var wanted: Array = Array(screen.rules.sentence.group_words(screen.rules.sentence.word_groups[5])) if level == 0 else [5]
		runner.assert_true(selected == wanted and screen.board.story_text.highlights.size() == wanted.size(), "level %d click selects %s" % [level, str(wanted)])
		runner.assert_true(screen.board.story_text.labels[5].ink == Rr3Assets.CLUE_HOUNDS_PAPER_INK and harness.played.has(harness.effect(Rr3Assets.CLUE_HOUNDS_TOGGLE_EFFECT)), "a selected word is highlighted with a sound")
		harness.press(KEY_RIGHT)
		runner.assert_true(screen.focus == (screen.rules.sentence.word_groups[5] + 1 if level == 0 else 6), "level %d keys go on from the clicked word" % level)
		harness.stop()

func _test_reading(runner: Node) -> void:
	var harness = _start(runner, 2)
	harness.waiting()
	harness.finishes_sounds = false
	var screen = harness.screen()
	var clip = Rr3Assets.clue_sentence_voice(2, screen.rules.story_index, 0)
	harness.click_rect(Rr3Assets.CLUE_HOUNDS_BUTTON_RECTS[Rr3Assets.CLUE_HOUNDS_SPEAKER_BUTTON])
	runner.assert_true(harness.host.sound.is_playing_key(clip) and screen.board.button_marks[Rr3Assets.CLUE_HOUNDS_SPEAKER_BUTTON].visible, "the speaker reads the sentence")
	harness.click_word(0)
	runner.assert_true(not harness.host.sound.is_playing_key(clip) and screen.rules.selected[0] and not screen.board.button_marks[Rr3Assets.CLUE_HOUNDS_SPEAKER_BUTTON].visible, "input stops the reading and is still handled")
	harness.stop()

func _test_right(runner: Node) -> void:
	var harness = _start(runner)
	harness.waiting()
	var point = harness.effect(Rr3Assets.CLUE_HOUNDS_POINT_EFFECT)
	harness.played.clear()
	harness.played_ticks.clear()
	harness.solve()
	var screen = harness.screen()
	harness.step_until(func(): return screen.rules.sentence_index == 1, STEP_LIMIT)
	var ticks: Array = range(harness.played.size()).filter(func(ii): return harness.played[ii] == point).map(func(ii): return harness.played_ticks[ii])
	runner.assert_true(ticks.size() == 2 and ticks[1] - ticks[0] == 5, "two points sound 500 ms apart " + str(ticks))
	harness.waiting()
	runner.assert_true(screen.rules.points == 2 and screen.frame.meter_pieces.size() == 2 and harness.prompt() == Rr3ActivityFrame.NO_PROMPT, "the meter replaces the prompt")
	for ii in 2:
		harness.done()
		harness.close_feedback()
		harness.waiting()
	harness.played.clear()
	harness.solve()
	harness.step_until(func(): return screen.rules.sentence_index == 2, STEP_LIMIT)
	runner.assert_true(harness.played.count(point) == 1 and screen.rules.points == 3, "a third try earns one point")
	harness.stop()

func _test_wrong(runner: Node) -> void:
	var harness = _start(runner)
	harness.waiting()
	var screen = harness.screen()
	harness.done()
	harness.wait_phase(Rr3ClueHoundsScreen.Phase.FEEDBACK)
	runner.assert_true(screen.hosts.right.position == Vector2(Rr3Assets.CLUE_HOUNDS_RIGHT_POSITION) and screen.board.feedback_sprite.position == Vector2(Rr3Assets.CLUE_HOUNDS_FEEDBACK_POSITION), "the right host shows the bubble")
	runner.assert_true(screen.rules.try_index == 1 and harness.feedback_text() == harness.wording("clue_no_phrase") and harness.played.has(Rr3Assets.clue_feedback_voice(8265)) and harness.prompt() == Rr3Assets.ACTIVITY_PROMPT_TRY_AGAIN, "an empty answer uses a try")
	harness.click(Vector2(250, 150))
	harness.waiting()
	runner.assert_true(screen.board.feedback_sprite == null and not screen.hosts.right.visible and harness.prompt() == Rr3Assets.CLUE_HOUNDS_PROMPT_FIND_PHRASE, "a click closes the bubble")
	harness.click_word(harness.wrong_word())
	var part = screen.rules.sentence.group_parts[screen.rules.sentence.word_groups[harness.wrong_word()]]
	harness.played.clear()
	harness.done()
	harness.wait_phase(Rr3ClueHoundsScreen.Phase.FEEDBACK)
	runner.assert_true(harness.feedback_text() == harness.wording("clue_wrong_second", [screen.words.clue_part_label(part), screen.words.clue_part_meaning(part)]), "the second wrong try explains the part")
	var clips = Rr3Assets.clue_feedback_voices(Rr3ClueHoundsRules.Feedback.WRONG_SECOND, part, 0)
	runner.assert_true(harness.played.filter(func(key): return clips.has(key)) == Array(clips), "the feedback clips play in order")
	harness.press(KEY_ENTER)
	harness.waiting()
	harness.done()
	harness.wait_phase(Rr3ClueHoundsScreen.Phase.FEEDBACK)
	harness.press(KEY_ENTER)
	harness.step_until(func(): return screen.rules.sentence_index == 1, STEP_LIMIT)
	harness.waiting()
	harness.click_word(harness.wrong_word())
	harness.done()
	harness.close_feedback()
	harness.waiting()
	harness.done()
	harness.close_feedback()
	harness.waiting()
	var phrase = screen.rules.sentence.phrase_text(screen.rules.target_group)
	harness.done()
	harness.wait_phase(Rr3ClueHoundsScreen.Phase.FEEDBACK)
	var colored = screen.board.feedback_block.runs.filter(func(run): return run.ink == 181)
	runner.assert_true(colored.size() == 1 and colored[0].text == phrase and harness.prompt() == Rr3Assets.ACTIVITY_PROMPT_GO_ON and screen.rules.points == 0, "a reveal shows the colored phrase and go on")
	harness.stop()

func _test_word_feedback(runner: Node) -> void:
	var harness = _start(runner, 3)
	harness.waiting()
	var screen = harness.screen()
	harness.done()
	harness.wait_phase(Rr3ClueHoundsScreen.Phase.FEEDBACK)
	runner.assert_true(harness.feedback_text() == harness.wording("clue_no_word"), "word levels say no word")
	harness.press(KEY_ENTER)
	harness.waiting()
	harness.click_word(harness.target_words()[0])
	harness.done()
	harness.wait_phase(Rr3ClueHoundsScreen.Phase.FEEDBACK)
	runner.assert_true(harness.feedback_text() == harness.wording("clue_need_many", [harness.target_words().size()]) and harness.played.has(Rr3Assets.clue_count_voice(harness.target_words().size())), "missing words are counted")
	harness.stop()

func _test_keys(runner: Node) -> void:
	var harness = _start(runner)
	harness.waiting()
	var screen = harness.screen()
	var text = screen.board.story_text
	runner.assert_true(text.underlines.is_empty(), "no underline before the arrows")
	harness.press(KEY_RIGHT)
	runner.assert_true(screen.focus == 1 and text.underlines.size() == screen.rules.sentence.group_words(1).size(), "Right underlines the next group")
	harness.press(KEY_ENTER)
	runner.assert_true(screen.rules.selected[screen.rules.sentence.group_words(1)[0]], "Enter selects the focused group")
	harness.press(KEY_LEFT)
	harness.press(KEY_LEFT)
	runner.assert_true(screen.focus == screen.focus_item_count() + 1 and screen.board.button_marks[Rr3Assets.CLUE_HOUNDS_SPEAKER_BUTTON].visible, "Left wraps to the speaker")
	harness.press(KEY_LEFT)
	harness.press(KEY_ENTER)
	harness.step(2)
	runner.assert_true(screen.rules.try_index == 1, "Enter on Done submits")
	harness.stop()

func _test_new_story(runner: Node) -> void:
	var harness = _start(runner)
	harness.module.session.set_second_instruction_mask(PROFILE_NAME, 0)
	harness.waiting()
	var screen = harness.screen()
	var first_story = screen.rules.story_index
	for ii in Rr3ClueHoundsRules.SENTENCE_COUNT:
		harness.fail_sentence()
	runner.assert_true(harness.prompt() == Rr3Assets.ACTIVITY_PROMPT_GO_ON, "a third empty try says go on")
	runner.assert_true(harness.step_until(func(): return harness.module.flow.top_screen() is Rr3InstructionDialog, STEP_LIMIT) >= 0, "a story under ten points gives the second instruction")
	harness.played.clear()
	harness.press(KEY_ENTER)
	runner.assert_true(harness.step_until(func(): return screen.board.card != null, STEP_LIMIT) >= 0 and not screen.board.paper.visible and harness.prompt() == Rr3ActivityFrame.NO_PROMPT, "the new story card comes up over a cleared room and bar")
	runner.assert_true(harness.step_until(func(): return harness.live_actor(Rr3Assets.CLUE_HOUNDS_NEW_STORY) != null, STEP_LIMIT) >= 0 and harness.played.has(harness.effect(Rr3Assets.CLUE_HOUNDS_CARD_EFFECT)), "the story animation follows the card")
	harness.waiting()
	runner.assert_true(screen.rules.story_index != first_story and screen.rules.points == 0 and screen.board.card == null, "a new story starts from no points")
	for ii in Rr3ClueHoundsRules.SENTENCE_COUNT:
		harness.fail_sentence()
	harness.waiting()
	runner.assert_true(screen.stories_started == 3 and harness.module.flow.overlays().is_empty(), "the second instruction shows once")
	harness.stop()

func _test_locks_and_exits(runner: Node) -> void:
	var harness = _start(runner)
	harness.finishes_sounds = false
	harness.wait_phase(Rr3ClueHoundsScreen.Phase.LINE)
	var screen = harness.screen()
	harness.click_word(0)
	harness.done()
	harness.press(KEY_RIGHT)
	runner.assert_true(screen.phase == Rr3ClueHoundsScreen.Phase.LINE and screen.rules.try_index == 0 and not screen.rules.selected[0] and screen.focus == 0, "input during a line changes nothing")
	harness.stop()
	for state in ["line", "waiting", "feedback", "card"]:
		harness = _start(runner)
		_reach(harness, state)
		harness.press(KEY_ESCAPE)
		runner.assert_true(harness.step_until(func(): return harness.module.flow.base_screen() is Rr3MainMenuScreen, STEP_LIMIT) >= 0, "Escape leaves from the " + state)
		harness.stop()
		harness = _start(runner)
		_reach(harness, state)
		harness.click_rect(Rr3Assets.ACTIVITY_BACK_RECT)
		runner.assert_true(harness.step_until(func(): return harness.module.flow.base_screen() is Rr3MainMenuScreen, STEP_LIMIT) >= 0, "the back region leaves from the " + state)
		harness.stop()

func _reach(harness: Harness, state: String) -> void:
	match state:
		"line":
			harness.wait_phase(Rr3ClueHoundsScreen.Phase.LINE)
		"waiting":
			harness.waiting()
		"feedback":
			harness.waiting()
			harness.done()
			harness.wait_phase(Rr3ClueHoundsScreen.Phase.FEEDBACK)
		"card":
			harness.waiting()
			for ii in Rr3ClueHoundsRules.SENTENCE_COUNT:
				harness.fail_sentence()
			var screen = harness.screen()
			harness.step_until(func(): return screen.board.card != null, STEP_LIMIT)

func _test_instruction_and_options(runner: Node) -> void:
	var harness = _start(runner, 0, 3, false)
	runner.assert_true(harness.step_until(func(): return harness.module.flow.top_screen() is Rr3InstructionDialog, STEP_LIMIT) >= 0 and harness.screen().rules.sentence == null, "the level instruction opens the story")
	harness.press(KEY_ENTER)
	harness.waiting()
	var screen = harness.screen()
	harness.click_rect(Rr3Assets.ACTIVITY_OPTIONS_BUTTON_RECT)
	runner.assert_true(harness.module.flow.top_screen() is Rr3OptionsScreen, "the options button opens the overlay")
	harness.press(KEY_ESCAPE)
	harness.step(2)
	harness.module.session.set_level_instruction_mask(PROFILE_NAME, ALL_INSTRUCTIONS_SEEN)
	harness.module.open_level_picker(CLUE)
	var dialog = harness.module.flow.top_screen() as TlcFormDialog
	harness.click_rect(dialog.hotspots.spot_rect("radio:%s:2" % Rr3LevelDialogs.LEVEL_GROUP))
	harness.click_rect(dialog.hotspots.spot_rect(dialog.button_spot(Rr3LevelDialogs.DONE)))
	var previous = screen.get_instance_id()
	harness.step_until(func(): return harness.screen() != null and harness.screen().get_instance_id() != previous, STEP_LIMIT)
	harness.waiting()
	runner.assert_true(harness.screen().get_instance_id() != previous and harness.screen().restarted and harness.screen().rules.level == 2 and harness.screen().frame.tokens.is_empty(), "a level change restarts on the board with no rounds")
	harness.stop()
