extends "res://testing/suites/rr3_clue_hounds_tests.gd"

const MOVIE_STEP_LIMIT = 2000

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	var counter = ErrorCounter.new()
	OS.add_logger(counter)
	_test_intro(runner)
	_test_award_and_reread(runner)
	_test_pictures(runner)
	_test_mystery_answers(runner)
	_test_deadline(runner)
	_test_part_two_exits(runner)
	await runner.get_tree().process_frame
	OS.remove_logger(counter)
	var errors = counter.messages.filter(func(message): return not message.begins_with("FAIL: "))
	runner.assert_true(errors.is_empty(), "Clue Hounds part two logs no errors " + str(errors))

func _enter_movie(runner: Node, level: int, voice: bool) -> Harness:
	var harness = _start(runner, level, 0, true, voice)
	harness.module.show_main_menu()
	harness.step_until(func(): return harness.module.flow.base_screen() is Rr3MainMenuScreen, STEP_LIMIT)
	harness.played.clear()
	harness.played_ticks.clear()
	harness.module.show_activity(CLUE)
	harness.step_until(func(): return harness.movies() != null and harness.movies().actor != null, STEP_LIMIT)
	return harness

func _on_board(harness: Harness) -> bool:
	return harness.step_until(func(): return harness.screen() != null, MOVIE_STEP_LIMIT) >= 0

func _waiting_view(harness: Harness, view: Rr3ClueHoundsMystery.View) -> bool:
	return harness.step_until(func():
		var screen = harness.screen()
		return screen != null and screen.mystery.view == view and screen.phase == Rr3ClueHoundsScreen.Phase.WAITING, MOVIE_STEP_LIMIT) >= 0

func _earn(harness: Harness) -> void:
	for ii in Rr3ClueHoundsRules.SENTENCE_COUNT:
		harness.solve()

func _to_reread(runner: Node, rounds: int = 0, level: int = 0) -> Harness:
	var harness = _start(runner, level, rounds)
	_earn(harness)
	_waiting_view(harness, Rr3ClueHoundsMystery.View.REREAD)
	return harness

func _to_pictures(runner: Node, rounds: int = 0, level: int = 0) -> Harness:
	var harness = _to_reread(runner, rounds, level)
	harness.done()
	_waiting_view(harness, Rr3ClueHoundsMystery.View.PICTURES)
	return harness

func _story(harness: Harness) -> Dictionary:
	return harness.module.words().clue_stories(harness.screen().rules.level)[harness.screen().rules.story_index]

func _answer_position(harness: Harness, right: bool) -> int:
	var order = harness.screen().rules.picture_order
	var answer = _story(harness).pictures[0]
	for ii in order.size():
		if (order[ii] == answer) == right:
			return ii
	return 0

func _pick(harness: Harness, right: bool) -> void:
	harness.click_rect(Rr3Assets.CLUE_HOUNDS_PICTURE_RECTS[_answer_position(harness, right)])
	harness.done()
	harness.wait_phase(Rr3ClueHoundsScreen.Phase.FEEDBACK)

func _test_intro(runner: Node) -> void:
	for level in Rr3Assets.CLUE_HOUNDS_INTRO_MOVIES.size():
		var movie: Dictionary = Rr3Assets.CLUE_HOUNDS_INTRO_MOVIES[level]
		var harness = _enter_movie(runner, level, true)
		runner.assert_true(harness.movies().script_data == movie and harness.movies().stage.palette_key == movie.palette, "level %d shows its intro movie" % level)
		runner.assert_true(_on_board(harness), "level %d intro ends on the board" % level)
		var clips: Array = movie.voices.map(func(sound_id): return Rr3Assets.clue_host_voice(sound_id))
		var cue_keys: Array = movie.cues.map(func(cue): return harness.module.bank_sound(Rr3Assets.CLUE_HOUNDS_MOVIE_BANK, cue[1] & ~Rr3Assets.CLUE_HOUNDS_CUE_STOP))
		runner.assert_true(harness.played.filter(func(key): return clips.has(key)) == clips and not harness.played.any(func(key): return cue_keys.has(key)), "level %d voice intro plays both clips and no cues" % level)
		harness.stop()
		harness = _enter_movie(runner, level, false)
		var actor_screen = harness.movies()
		var seen: Array = []
		var wanted: Array = movie.cues.filter(func(cue): return cue[1] & Rr3Assets.CLUE_HOUNDS_CUE_STOP == 0).map(func(cue): return [cue[0], harness.module.bank_sound(Rr3Assets.CLUE_HOUNDS_MOVIE_BANK, cue[1])])
		for ii in MOVIE_STEP_LIMIT:
			if harness.movies() == null:
				break
			var current = harness.host.sound.current_key()
			if current != "" and (seen.is_empty() or seen.back()[1] != current):
				seen.append([actor_screen.movie_tick - 1, current])
			if actor_screen.actor != null and actor_screen.actor.state == TlcActor.ActorState.STOPPED:
				harness.drain_sounds()
			harness.host.clock.step_ticks(1)
		runner.assert_true(harness.screen() != null and seen == wanted and not harness.played.any(func(key): return clips.has(key)), "level %d silent-voice intro plays cues at their ticks %s" % [level, str(seen)])
		harness.stop()
	for skip in ["enter", "space", "click"]:
		var harness = _enter_movie(runner, 0, true)
		harness.finishes_sounds = false
		if skip == "click":
			harness.click(Vector2(256, 150))
		else:
			harness.press(KEY_ENTER if skip == "enter" else KEY_SPACE)
		runner.assert_true(harness.step_until(func(): return harness.screen() != null, 60) >= 0 and not harness.screen().restarted, skip + " ends the intro")
		harness.stop()
	var harness = _enter_movie(runner, 0, true)
	harness.press(KEY_ESCAPE)
	runner.assert_true(harness.step_until(func(): return harness.module.flow.base_screen() is Rr3MainMenuScreen, STEP_LIMIT) >= 0, "Escape leaves the intro")
	harness.module.restart_activity(CLUE)
	runner.assert_true(_on_board(harness) and harness.screen().restarted, "a restart skips the intro")
	harness.stop()

func _test_award_and_reread(runner: Node) -> void:
	var harness = _start(runner, 1, 2)
	harness.module.session.set_second_instruction_mask(PROFILE_NAME, 0)
	_earn(harness)
	var screen = harness.screen()
	var session = harness.module.session
	runner.assert_true(harness.step_until(func(): return harness.module.flow.top_screen() is Rr3InstructionDialog, MOVIE_STEP_LIMIT) >= 0, "the first token gives the story dialog")
	runner.assert_true(session.is_finished(PROFILE_NAME, CLUE) and int(session.story(PROFILE_NAME, CLUE).text_id) == screen.rules.text_id and session.round_count(PROFILE_NAME, CLUE) == 3, "the story is saved with the token")
	runner.assert_true(screen.frame.tokens.size() == 3, "the token slid into place")
	harness.press(KEY_ENTER)
	_waiting_view(harness, Rr3ClueHoundsMystery.View.REREAD)
	var block = screen.mystery.story_block
	runner.assert_true(block != null and block.runs[0].ink == Rr3Assets.CLUE_HOUNDS_STORY_TEXT_INK and _story(harness).sentences.all(func(sentence): return block.runs[0].text.contains(sentence.back().text + sentence.back().tail)) and harness.prompt() == Rr3Assets.CLUE_HOUNDS_PROMPT_REREAD, "the reread screen shows the whole story")
	harness.played.clear()
	harness.played_ticks.clear()
	harness.click_rect(Rr3Assets.CLUE_HOUNDS_BUTTON_RECTS[Rr3Assets.CLUE_HOUNDS_SPEAKER_BUTTON])
	harness.step_until(func(): return screen.reading_clip == "", STEP_LIMIT)
	var clips: Array = range(Rr3ClueHoundsRules.SENTENCE_COUNT).map(func(ii): return Rr3Assets.clue_sentence_voice(1, screen.rules.story_index, ii))
	runner.assert_true(harness.played == clips, "the speaker reads five sentences " + str(harness.played))
	harness.done()
	runner.assert_true(_waiting_view(harness, Rr3ClueHoundsMystery.View.PICTURES), "Done continues to the pictures")
	harness.stop()

func _test_pictures(runner: Node) -> void:
	var harness = _to_pictures(runner)
	var screen = harness.screen()
	var mystery = screen.mystery
	var rects: Array = mystery.pictures.map(func(sprite): return Vector2i(sprite.position))
	runner.assert_true(rects == Rr3Assets.CLUE_HOUNDS_PICTURE_RECTS.map(func(box): return box.position), "four pictures sit at their places")
	runner.assert_true(harness.played.has(Rr3Assets.clue_question_voice(0, screen.rules.story_index)) and screen.board.sign_sprite != null and harness.prompt() == Rr3Assets.CLUE_HOUNDS_PROMPT_MYSTERY, "the question is asked")
	var order = screen.rules.picture_order
	runner.assert_true(mystery.focus == 0 and mystery.caption_block.runs[0].text == screen.words.clue_mystery_caption(order[0]) and not mystery.outlines.is_empty(), "focus starts on the first picture")
	harness.click_rect(Rr3Assets.CLUE_HOUNDS_PICTURE_RECTS[2])
	harness.step(2)
	runner.assert_true(mystery.focus == 2 and mystery.caption_block.runs[0].text == screen.words.clue_mystery_caption(order[2]) and screen.phase == Rr3ClueHoundsScreen.Phase.WAITING and screen.rules.mystery_wrong == 0, "a click only focuses")
	harness.finishes_sounds = false
	harness.click_rect(Rr3Assets.CLUE_HOUNDS_BUTTON_RECTS[Rr3Assets.CLUE_HOUNDS_SPEAKER_BUTTON])
	runner.assert_true(harness.host.sound.is_playing_key(Rr3Assets.clue_caption_voice(order[2], mystery.caption_variant)), "the speaker reads the focused caption")
	harness.press(KEY_RIGHT)
	runner.assert_true(not harness.host.sound.is_playing_key(Rr3Assets.clue_caption_voice(order[2], mystery.caption_variant)) and mystery.focus == 3, "input stops the caption")
	harness.finishes_sounds = true
	harness.click_rect(Rr3Assets.CLUE_HOUNDS_BUTTON_RECTS[Rr3Assets.CLUE_HOUNDS_STORY_BUTTON])
	runner.assert_true(_waiting_view(harness, Rr3ClueHoundsMystery.View.REREAD) and mystery.pictures.is_empty(), "the story button rereads")
	harness.played.clear()
	harness.press(KEY_ENTER)
	runner.assert_true(_waiting_view(harness, Rr3ClueHoundsMystery.View.PICTURES) and mystery.focus == 3 and mystery.pictures.size() == 4, "the pictures return with the focus kept")
	runner.assert_true(harness.played.has(Rr3Assets.clue_question_voice(0, screen.rules.story_index)), "and the question is asked again")
	harness.press(KEY_RIGHT)
	runner.assert_true(mystery.focus == 4 and screen.board.button_marks[Rr3Assets.CLUE_HOUNDS_STORY_BUTTON].visible, "Right reaches the story button")
	harness.done()
	harness.wait_phase(Rr3ClueHoundsScreen.Phase.FEEDBACK)
	runner.assert_true(harness.feedback_text() == harness.wording("clue_no_picture") and harness.played.has(Rr3Assets.clue_feedback_voice(8284)) and screen.rules.mystery_wrong == 0, "Done without a picture uses no try")
	harness.press(KEY_ENTER)
	runner.assert_true(_waiting_view(harness, Rr3ClueHoundsMystery.View.PICTURES), "and the mystery goes on")
	harness.stop()

func _test_mystery_answers(runner: Node) -> void:
	var harness = _to_pictures(runner)
	var screen = harness.screen()
	_pick(harness, true)
	var praise = screen.mystery.praise
	runner.assert_true(screen.board.praise_sprite != null and screen.board.praise_sprite.cel == praise and harness.played.has(Rr3Assets.clue_feedback_voice(Rr3Assets.CLUE_HOUNDS_PRAISE_VOICE_IDS[praise])) and harness.prompt() == Rr3Assets.ACTIVITY_PROMPT_GO_ON, "a right answer is praised")
	harness.press(KEY_ENTER)
	runner.assert_true(harness.step_until(func(): return screen.board.card != null, MOVIE_STEP_LIMIT) >= 0 and not screen.mystery.is_open() and screen.mystery.pictures.is_empty(), "the next story follows")
	harness.waiting()
	runner.assert_true(screen.rules.points == 0 and screen.board.mystery_holder.get_child_count() == 0, "the mystery is cleared away")
	harness.stop()
	harness = _to_pictures(runner)
	screen = harness.screen()
	_pick(harness, false)
	runner.assert_true(harness.feedback_text() == harness.wording("clue_try_again") and harness.prompt() == Rr3Assets.ACTIVITY_PROMPT_TRY_AGAIN, "a first miss asks again")
	harness.press(KEY_ENTER)
	_waiting_view(harness, Rr3ClueHoundsMystery.View.PICTURES)
	_pick(harness, false)
	runner.assert_true(harness.feedback_text() == harness.wording("clue_answer", [_story(harness).answer_name]) and harness.played.has(Rr3Assets.clue_answer_voice(_story(harness).pictures[0])) and harness.prompt() == Rr3Assets.ACTIVITY_PROMPT_GO_ON, "a second miss gives the answer")
	harness.click(Vector2(250, 150))
	runner.assert_true(harness.step_until(func(): return screen.board.card != null, MOVIE_STEP_LIMIT) >= 0, "and continues")
	harness.stop()

func _test_deadline(runner: Node) -> void:
	for level in [0, 3]:
		var harness = _to_pictures(runner, 6, level)
		var next_level = mini(level + 1, 3)
		harness.finishes_sounds = true
		_pick(harness, true)
		harness.press(KEY_ENTER)
		runner.assert_true(harness.step_until(func(): return harness.movies() != null and harness.movies().actor != null, MOVIE_STEP_LIMIT) >= 0, "the seventh token starts the deadline")
		var session = harness.module.session
		runner.assert_true(session.round_count(PROFILE_NAME, CLUE) == 0 and session.level(PROFILE_NAME, CLUE) == next_level, "the new level and counter are saved")
		var movies = harness.movies()
		var wanted: Array = [Rr3Assets.CLUE_HOUNDS_DEADLINE_MOVIES[next_level - 1], Rr3Assets.CLUE_HOUNDS_INTRO_MOVIES[next_level]]
		if level == 3:
			wanted = Rr3Assets.CLUE_HOUNDS_DEADLINE_MOVIES + [Rr3Assets.CLUE_HOUNDS_INTRO_MOVIES[3]]
		var shown: Array = [movies.script_data]
		for ii in wanted.size() - 1:
			harness.press(KEY_ENTER)
			harness.step(2)
			shown.append(movies.script_data)
		runner.assert_true(shown == wanted, "level %d deadline plays its parts in order" % level)
		harness.press(KEY_ENTER)
		runner.assert_true(_on_board(harness) and harness.screen().rules.level == next_level, "the board returns at the new level")
		harness.waiting()
		runner.assert_true(harness.screen().board.card == null and harness.screen().stories_started == 1, "the first story has no card")
		harness.stop()
	var harness = _to_pictures(runner, 6)
	_pick(harness, true)
	harness.press(KEY_ENTER)
	harness.step_until(func(): return harness.movies() != null and harness.movies().actor != null, MOVIE_STEP_LIMIT)
	harness.press(KEY_SPACE)
	runner.assert_true(harness.step_until(func(): return harness.screen() != null, 60) >= 0, "Space ends the deadline chain")
	harness.stop()

func _test_part_two_exits(runner: Node) -> void:
	for state in ["reread", "pictures", "feedback"]:
		var harness = _to_reread(runner) if state == "reread" else _to_pictures(runner)
		var story_id = harness.screen().rules.text_id
		if state == "feedback":
			_pick(harness, false)
		harness.press(KEY_ESCAPE)
		runner.assert_true(harness.step_until(func(): return harness.module.flow.base_screen() is Rr3MainMenuScreen, STEP_LIMIT) >= 0, "Escape leaves from the mystery " + state)
		var session = harness.module.session
		runner.assert_true(session.round_count(PROFILE_NAME, CLUE) == 1 and int(session.story(PROFILE_NAME, CLUE).text_id) == story_id, "the token and story stay after leaving the " + state)
		harness.stop()
	var harness = _to_pictures(runner)
	harness.click_rect(Rr3Assets.ACTIVITY_OPTIONS_BUTTON_RECT)
	runner.assert_true(harness.module.flow.top_screen() is Rr3OptionsScreen and not harness.host.text_entry_active, "options open over the mystery and no typing is requested")
	harness.stop()
