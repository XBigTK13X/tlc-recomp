extends "res://testing/suites/rr3_sneak_peek_tests.gd"

const MOVIE_LIMIT = 4000
const MUSIC = Rr3Assets.SNEAK_PEEK_MUSIC

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	var counter = ErrorCounter.new()
	OS.add_logger(counter)
	_test_intro(runner)
	_test_intro_skips(runner)
	_test_award(runner)
	_test_cartoon_focus(runner)
	_test_cartoons(runner)
	_test_cartoon_sounds(runner)
	_test_cartoon_cels(runner)
	_test_readings(runner)
	_test_next_story(runner)
	_test_deadline(runner)
	await runner.get_tree().process_frame
	OS.remove_logger(counter)
	var errors = counter.messages.filter(func(message): return not message.begins_with("FAIL: "))
	runner.assert_true(errors.is_empty(), "Sneak Peek part two logs no errors " + str(errors))

func _movies(harness: Harness) -> Rr3SneakPeekMovies:
	return harness.module.flow.base_screen() as Rr3SneakPeekMovies

func _enter_intro(runner: Node, level: int = 0) -> Harness:
	var harness = _start(runner, level)
	harness.module.show_activity(PEEK)
	harness.step_until(func(): return _movies(harness) != null and _movies(harness).part != Rr3SneakPeekMovies.Part.NONE, STEP_LIMIT)
	harness.played.clear()
	return harness

func _watch_movies(harness: Harness) -> Dictionary:
	var seen = {"scenes": [], "sheets": [], "music": [], "loops": []}
	for ii in MOVIE_LIMIT:
		var movies = _movies(harness)
		if movies == null:
			break
		if movies.part == Rr3SneakPeekMovies.Part.MOVIE:
			if seen.scenes.is_empty() or seen.scenes.back() != movies.scene:
				seen.scenes.append(movies.scene)
				seen.music.append(harness.host.use_music_player().current_key())
				seen.loops.append(movies.loop_actor != null)
			if movies.actor != null and (seen.sheets.is_empty() or seen.sheets.back() != movies.actor.sheet.key):
				seen.sheets.append(movies.actor.sheet.key)
		harness.step(1)
	return seen

func _scene_sheets(scenes: Array) -> Array:
	var sheets: Array = []
	for scene in scenes:
		sheets.append_array(scene.sheets)
	return sheets

func _test_intro(runner: Node) -> void:
	for level in Rr3SneakPeekRules.MAX_LEVEL + 1:
		var harness = _start(runner, level)
		harness.played.clear()
		harness.module.show_activity(PEEK)
		var scenes: Array = Rr3Assets.SNEAK_PEEK_INTRO_MOVIES[level]
		var seen = _watch_movies_to_title(harness)
		runner.assert_true(seen.scenes == scenes and seen.sheets == _scene_sheets(scenes), "level %d plays both parts in order %s" % [level, str(seen.sheets)])
		runner.assert_true(seen.music == [MUSIC, MUSIC] and seen.loops == [false, true], "music plays and part two has its loop actor")
		var wanted: Array = []
		for scene in scenes:
			for voice in scene.voices:
				wanted.append(harness.line(voice[1]))
		runner.assert_true(harness.played.filter(func(key): return wanted.has(key)) == wanted, "the intro voices play in order")
		var movies = _movies(harness)
		runner.assert_true(movies != null and movies.stage.palette_key == Rr3Assets.SNEAK_PEEK_TITLE_PALETTE and not harness.host.use_music_player().current_key() == MUSIC, "the title card shows without music")
		var started = harness.host.clock.tick_count
		harness.step_until(func(): return harness.screen() != null, STEP_LIMIT)
		var shown = harness.host.clock.tick_count - started
		runner.assert_true(shown >= Rr3Assets.SNEAK_PEEK_TITLE_WAIT_TICKS - 2 and shown <= Rr3Assets.SNEAK_PEEK_TITLE_WAIT_TICKS + 3, "the title card lasts four seconds " + str(shown))
		runner.assert_true(harness.played.has(harness.line(Rr3Assets.SNEAK_PEEK_TITLE_VOICES[level])), "the title voice plays")
		harness.stop()

func _watch_movies_to_title(harness: Harness) -> Dictionary:
	var seen = {"scenes": [], "sheets": [], "music": [], "loops": []}
	for ii in MOVIE_LIMIT:
		var movies = _movies(harness)
		if movies != null and movies.part == Rr3SneakPeekMovies.Part.TITLE:
			break
		if movies != null and movies.part == Rr3SneakPeekMovies.Part.MOVIE:
			if seen.scenes.is_empty() or seen.scenes.back() != movies.scene:
				seen.scenes.append(movies.scene)
				seen.music.append(harness.host.use_music_player().current_key())
				seen.loops.append(movies.loop_actor != null)
			if movies.actor != null and (seen.sheets.is_empty() or seen.sheets.back() != movies.actor.sheet.key):
				seen.sheets.append(movies.actor.sheet.key)
		harness.step(1)
	return seen

func _test_intro_skips(runner: Node) -> void:
	var scenes: Array = Rr3Assets.SNEAK_PEEK_INTRO_MOVIES[0]
	var harness = _enter_intro(runner)
	harness.press(KEY_ENTER)
	harness.step(2)
	runner.assert_true(_movies(harness).scene == scenes[1], "Enter skips a part")
	harness.click(Vector2(256, 100))
	harness.step(2)
	runner.assert_true(_movies(harness).part == Rr3SneakPeekMovies.Part.TITLE, "a click skips the second part")
	harness.press(KEY_ENTER)
	runner.assert_true(harness.step_until(func(): return harness.screen() != null, STEP_LIMIT) >= 0, "Enter ends the title card")
	harness.module.restart_activity(PEEK)
	harness.step(3)
	runner.assert_true(_movies(harness) == null and harness.screen() != null and harness.screen().restarted, "a restart skips the intro")
	harness.stop()
	harness = _enter_intro(runner)
	harness.press(KEY_SPACE)
	runner.assert_true(harness.step_until(func(): return harness.screen() != null, STEP_LIMIT) >= 0 and harness.host.use_music_player().current_key() != MUSIC, "Space skips to the board")
	harness.stop()
	for title in [false, true]:
		harness = _enter_intro(runner)
		if title:
			harness.press(KEY_ENTER)
			harness.step(2)
			harness.press(KEY_ENTER)
			harness.step(2)
		harness.press(KEY_ESCAPE)
		runner.assert_true(harness.step_until(func(): return harness.module.flow.base_screen() is Rr3MainMenuScreen, STEP_LIMIT) >= 0, "Escape leaves the intro and title card")
		harness.stop()

func _earn(harness: Harness) -> void:
	for ii in Rr3SneakPeekRules.QUESTION_COUNT:
		harness.answer(true)

func _reach_menu(harness: Harness) -> Rr3SneakPeekScreen:
	_earn(harness)
	harness.wait_phase(Rr3SneakPeekScreen.Phase.MENU)
	return harness.screen()

func _spot(screen: Rr3SneakPeekScreen, button: int) -> Rect2i:
	return screen.hotspots.spot_rect(Rr3SneakPeekCartoon.SPOT_PREFIX + str(button))

func _button_cels(screen: Rr3SneakPeekScreen) -> Array:
	return screen.cartoon.buttons.map(func(sprite): return sprite.cel)

func _test_award(runner: Node) -> void:
	var harness = _start(runner, 0, 2)
	harness.module.session.set_second_instruction_mask(PROFILE_NAME, 0)
	var screen = harness.screen()
	_earn(harness)
	harness.step_until(func(): return screen.frame.tokens.size() == 3 or not screen.actors().is_empty(), STEP_LIMIT)
	var session = harness.module.session
	runner.assert_true(session.is_finished(PROFILE_NAME, PEEK) and session.story(PROFILE_NAME, PEEK).get("text_id") == screen.rules.story.text_id and session.round_count(PROFILE_NAME, PEEK) == 3, "the story and token are saved before the award")
	runner.assert_true(harness.step_until(func(): return harness.module.flow.top_screen() is Rr3InstructionDialog, MOVIE_LIMIT) >= 0 and screen.frame.tokens.size() == 3, "the token slides and the story dialog shows")
	harness.press(KEY_ENTER)
	harness.wait_phase(Rr3SneakPeekScreen.Phase.MENU)
	runner.assert_true(screen.board.page_block != null and "".join(screen.board.page_block.runs.map(func(run): return run.text)) == screen.rules.story.story_text, "the story page shows")
	runner.assert_true(screen.cartoon.buttons.all(func(sprite): return sprite.visible) and _button_cels(screen) == [10, 9, 17] and screen.frame.prompt_index == Rr3Assets.SNEAK_PEEK_PROMPT_CARTOON, "three buttons show with CARTOON pressed " + str(_button_cels(screen)))
	for ii in 3:
		runner.assert_true(_spot(screen, ii) == Rr3Assets.SNEAK_PEEK_BUTTON_RECTS[ii], "a button answers taps")
	runner.assert_true(harness.played.count(harness.effect(Rr3Assets.SNEAK_PEEK_EFFECT_BUTTON_MOVE)) == 3 and not harness.host.text_entry_active, "buttons appear one by one with their effect and no text entry")
	harness.press(KEY_ESCAPE)
	harness.step(3)
	runner.assert_true(harness.module.flow.base_screen() is Rr3MainMenuScreen and session.round_count(PROFILE_NAME, PEEK) == 3 and session.is_finished(PROFILE_NAME, PEEK), "leaving keeps the counter and story")
	harness.stop()

func _test_cartoon_focus(runner: Node) -> void:
	var harness = _start(runner)
	var screen = _reach_menu(harness)
	harness.press(KEY_DOWN)
	runner.assert_true(screen.cartoon.focus == 1 and _button_cels(screen) == [4, 11, 17], "an arrow focuses DONE")
	harness.press(KEY_LEFT)
	runner.assert_true(screen.cartoon.focus == 0, "an arrow focuses CARTOON again")
	harness.press(KEY_ENTER)
	runner.assert_true(harness.step_until(func(): return screen.phase == Rr3SneakPeekScreen.Phase.CARTOON, STEP_LIMIT) >= 0, "Enter on CARTOON plays it")
	harness.wait_phase(Rr3SneakPeekScreen.Phase.MENU)
	harness.press(KEY_RIGHT)
	harness.press(KEY_ENTER)
	runner.assert_true(harness.step_until(func(): return screen.stories_started == 2, STEP_LIMIT) >= 0, "Enter on DONE leaves")
	harness.stop()

func _test_cartoons(runner: Node) -> void:
	var harness = _start(runner)
	var screen = _reach_menu(harness)
	for set_index in Rr3Assets.SNEAK_PEEK_CARTOON_SETS.size():
		var cartoon_set: Dictionary = Rr3Assets.SNEAK_PEEK_CARTOON_SETS[set_index]
		var number = 1
		screen.rules.story.set = set_index
		screen.rules.story.cartoon = number
		harness.wait_phase(Rr3SneakPeekScreen.Phase.MENU)
		harness.click_rect(_spot(screen, Rr3SneakPeekCartoon.CartoonButton.CARTOON))
		var sheets: Array = []
		var backgrounds: Array = []
		var checked = true
		for ii in MOVIE_LIMIT:
			harness.step(1)
			var actor = screen.cartoon.actor
			if actor != null and (sheets.is_empty() or sheets.back() != screen.cartoon.sheet_key):
				sheets.append(screen.cartoon.sheet_key)
				backgrounds.append(screen.board.cartoon_background.sheet.key)
				checked = checked and Vector2i(actor.position) == cartoon_set.offset and screen.stage.palette_key == cartoon_set.palette and screen.cartoon.bank_key == cartoon_set.bank
			if screen.phase == Rr3SneakPeekScreen.Phase.MENU:
				break
		var wanted: Array = cartoon_set.sheets[number - 1].filter(func(key): return key != "")
		runner.assert_true(sheets == wanted and checked, "set %d plays %s with its palette, bank, and offset" % [set_index, str(sheets)])
		runner.assert_true(backgrounds == cartoon_set.backgrounds.slice(0, wanted.size()), "set %d uses its backgrounds %s" % [set_index, str(backgrounds)])
		runner.assert_true(screen.frame.prompt_index == Rr3Assets.SNEAK_PEEK_PROMPT_DONE and screen.stage.palette_key == Rr3Assets.SNEAK_PEEK_PALETTE and screen.board.page_block != null, "the story page returns")
	harness.stop()

func _test_cartoon_sounds(runner: Node) -> void:
	var harness = _start(runner)
	var screen = _reach_menu(harness)
	screen.rules.story.set = 0
	screen.rules.story.cartoon = 1
	harness.click_rect(_spot(screen, Rr3SneakPeekCartoon.CartoonButton.CARTOON))
	harness.finishes_sounds = false
	runner.assert_true(harness.step_until(func(): return screen.cartoon.effects.playing_handles().size() > 1, STEP_LIMIT) >= 0, "cartoon effects sound together")
	harness.press(KEY_ESCAPE)
	runner.assert_true(screen.cartoon.effects.is_idle(), "Escape stops them")
	harness.stop()

func _test_cartoon_cels(runner: Node) -> void:
	var pack = TlcPack.open_path(PACK_PATH)
	var blank: Array = []
	for cartoon_set in Rr3Assets.SNEAK_PEEK_CARTOON_SETS:
		for sheets in cartoon_set.sheets:
			for sheet_key in sheets:
				if sheet_key == "":
					continue
				var sheet = pack.sheet(sheet_key)
				for event in sheet.track(0):
					if event.is_cel() and sheet.cel_size(event.code).x <= 1:
						blank.append(sheet_key)
						break
	runner.assert_true(blank.is_empty(), "every drawn cartoon cel exists " + str(blank))

func _test_readings(runner: Node) -> void:
	var harness = _start(runner)
	var screen = _reach_menu(harness)
	harness.played.clear()
	harness.click_rect(_spot(screen, Rr3SneakPeekCartoon.CartoonButton.SPEAKER))
	harness.wait_phase(Rr3SneakPeekScreen.Phase.READING)
	harness.wait_phase(Rr3SneakPeekScreen.Phase.MENU)
	var wanted: Array = []
	for ii in Rr3SneakPeekRules.QUESTION_COUNT:
		wanted.append(Rr3Assets.peek_sentence_voice(screen.rules.level, screen.rules.story_index, ii))
	runner.assert_true(harness.played.filter(func(key): return wanted.has(key)) == wanted and screen.cartoon.focus == 2, "the speaker reads the five sentences")
	harness.finishes_sounds = false
	harness.click_rect(_spot(screen, Rr3SneakPeekCartoon.CartoonButton.SPEAKER))
	harness.wait_phase(Rr3SneakPeekScreen.Phase.READING)
	harness.step(3)
	harness.press(KEY_DOWN)
	runner.assert_true(harness.step_until(func(): return screen.phase == Rr3SneakPeekScreen.Phase.MENU, STEP_LIMIT) >= 0, "input stops the readings")
	harness.module.set_voice(false)
	harness.step(2)
	runner.assert_true(not screen.cartoon.buttons[2].visible and _spot(screen, 2) == Rect2i(), "voice off hides the speaker")
	harness.stop()

func _test_next_story(runner: Node) -> void:
	var harness = _start(runner)
	var screen = _reach_menu(harness)
	harness.click_rect(_spot(screen, Rr3SneakPeekCartoon.CartoonButton.DONE))
	runner.assert_true(harness.step_until(func(): return screen.board.card != null, STEP_LIMIT) >= 0 and screen.cartoon.buttons.all(func(sprite): return not sprite.visible), "DONE hides the buttons and deals a new card")
	harness.waiting()
	runner.assert_true(screen.stories_started == 2 and screen.rules.points == 0, "the next story starts")
	harness.stop()

func _test_deadline(runner: Node) -> void:
	for level in [0, 3]:
		var harness = _start(runner, level, Rr3SneakPeekRules.ROUNDS_PER_DEADLINE - 1)
		var screen = _reach_menu(harness)
		harness.click_rect(_spot(screen, Rr3SneakPeekCartoon.CartoonButton.DONE))
		harness.step_until(func(): return _movies(harness) != null, STEP_LIMIT)
		var session = harness.module.session
		runner.assert_true(session.round_count(PROFILE_NAME, PEEK) == 0 and session.level(PROFILE_NAME, PEEK) == mini(level + 1, 3), "the counter clears and the level rises")
		var seen = _watch_movies(harness)
		var scenes: Array = Rr3Assets.SNEAK_PEEK_DEADLINE_MOVIES[Rr3SneakPeekRules.deadline_variant(level) - 1]
		runner.assert_true(seen.scenes == scenes and seen.sheets == _scene_sheets(scenes), "level %d deadline plays its groups %s" % [level, str(seen.sheets)])
		runner.assert_true(seen.music.all(func(key): return key == MUSIC), "the deadline has music")
		harness.waiting()
		runner.assert_true(harness.screen().board.card == null and harness.screen().rules.level == mini(level + 1, 3), "the board returns without a card")
		harness.stop()
	for skip in [KEY_ENTER, KEY_SPACE]:
		var harness = _start(runner)
		harness.module.show_peek_deadline(0)
		harness.step_until(func(): return _movies(harness) != null and _movies(harness).part == Rr3SneakPeekMovies.Part.MOVIE, STEP_LIMIT)
		harness.press(skip)
		harness.step(3)
		if skip == KEY_SPACE:
			harness.step_until(func(): return harness.screen() != null, STEP_LIMIT)
		if skip == KEY_ENTER:
			runner.assert_true(_movies(harness) != null and _movies(harness).scene == Rr3Assets.SNEAK_PEEK_DEADLINE_MOVIES[0][1], "Enter skips a group")
		else:
			runner.assert_true(harness.screen() != null, "Space ends the deadline")
		harness.stop()
