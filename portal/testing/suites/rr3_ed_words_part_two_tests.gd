extends "res://testing/suites/rr3_ed_words_tests.gd"

const MOVIE_STEP_LIMIT = 4000
const EARNED_ROUNDS = 2

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	var counter = ErrorCounter.new()
	OS.add_logger(counter)
	_test_donor_cels(runner)
	_test_intro(runner)
	_test_intro_skips(runner)
	_test_intro_line(runner)
	_test_earned_story(runner)
	_test_discarded_story(runner)
	_test_praise_voice_off(runner)
	_test_deadline(runner)
	_test_deadline_skips(runner)
	await runner.get_tree().process_frame
	OS.remove_logger(counter)
	var errors = counter.messages.filter(func(message): return not message.begins_with("FAIL: "))
	runner.assert_true(errors.is_empty(), "Ed Words part two logs no errors " + str(errors))

func _movies(harness: Harness) -> Rr3EdWordsMovies:
	return harness.module.flow.base_screen() as Rr3EdWordsMovies

func _enter_intro(runner: Node, level: int) -> Harness:
	var harness = _start(runner, level)
	harness.finishes_sounds = false
	harness.played.clear()
	harness.module.show_activity(ED_WORDS)
	harness.step_until(func(): return _movies(harness) != null and not _movies(harness).movie_actors.is_empty(), STEP_LIMIT)
	return harness

func _reaches_board(harness: Harness) -> bool:
	return harness.step_until(func(): return harness.screen() != null and harness.screen().phase != Rr3EdWordsScreen.Phase.BUSY, MOVIE_STEP_LIMIT) >= 0

func _test_donor_cels(runner: Node) -> void:
	var pack = TlcPack.open_path(PACK_PATH)
	var sheet = pack.sheet(Rr3Assets.ED_WORDS_INTRO_MOVIES[0].groups[0][0])
	var blanks = 0
	for track in sheet.tracks:
		for event in track:
			if event.is_cel() and sheet.cel_size(event.code) == Vector2i.ONE:
				blanks += 1
	runner.assert_true(blanks == 0, "the first intro sequence places no blank cels")

func _test_intro(runner: Node) -> void:
	for level in Rr3Assets.ED_WORDS_INTRO_MOVIES.size():
		var harness = _enter_intro(runner, level)
		var movies = _movies(harness)
		var expected: Dictionary = Rr3Assets.ED_WORDS_INTRO_MOVIES[level]
		var clip = Rr3Assets.ed_words_voice(Rr3Assets.ED_WORDS_INTRO_VOICE_IDS[level])
		runner.assert_true(movies.stage.palette_key == expected.palette and movies.movie_actors.size() == expected.groups[0].size(), "intro %d shows its first sequences" % level)
		harness.step(1)
		runner.assert_true(movies.sound_channel().is_playing_key(clip) and harness.module.host.use_music_player().is_idle(), "intro %d speaks its clip without music" % level)
		harness.finishes_sounds = true
		var groups_seen = {}
		harness.played.clear()
		var reached = harness.step_until(func():
			if _movies(harness) != null:
				groups_seen[_movies(harness).group_index] = true
			return harness.screen() != null and harness.screen().phase != Rr3EdWordsScreen.Phase.BUSY, MOVIE_STEP_LIMIT) >= 0
		runner.assert_true(reached and groups_seen.size() == expected.groups.size(), "intro %d plays every group and reaches the board" % level)
		runner.assert_true(not harness.played.any(func(key): return key.begins_with("SOUNDFX:")), "intro %d holds its effects back while voice is on" % level)
		harness.stop()

func _test_intro_skips(runner: Node) -> void:
	for skip_kind in ["Enter", "Space", "click"]:
		var harness = _enter_intro(runner, 0)
		match skip_kind:
			"Enter":
				harness.press(KEY_ENTER)
			"Space":
				harness.press(KEY_SPACE)
			"click":
				harness.click_rect(Rr3Assets.ACTIVITY_BACK_RECT)
		runner.assert_true(harness.step_until(func(): return harness.screen() != null, STEP_LIMIT) >= 0, skip_kind + " ends the intro")
		harness.stop()
	var harness = _enter_intro(runner, 0)
	harness.press(KEY_ESCAPE)
	runner.assert_true(harness.step_until(func(): return harness.module.flow.base_screen() is Rr3MainMenuScreen, STEP_LIMIT) >= 0, "Escape leaves the intro")
	harness.stop()

func _test_intro_line(runner: Node) -> void:
	var harness = _start(runner)
	harness.module.ed_words_intro_line = Rr3Assets.ED_WORDS_INTRO_LINE_COUNT - 1
	var last = Rr3Assets.ed_words_voice(Rr3Assets.ED_WORDS_INTRO_LINE_FIRST + Rr3Assets.ED_WORDS_INTRO_LINE_COUNT - 1)
	var first = Rr3Assets.ed_words_voice(Rr3Assets.ED_WORDS_INTRO_LINE_FIRST)
	for expected in [last, first]:
		var previous = harness.screen().get_instance_id()
		harness.finishes_sounds = false
		harness.module.show_ed_words_board(true)
		harness.step_until(func(): return harness.screen() != null and harness.screen().get_instance_id() != previous and harness.screen().phase == Rr3EdWordsScreen.Phase.INTRO_LINE, STEP_LIMIT)
		var screen = harness.screen()
		harness.step(1)
		runner.assert_true(screen.sound_channel().is_playing_key(expected) and screen.board.button_sprites.is_empty(), "the intro line %s plays before the buttons" % expected)
		harness.press(KEY_LEFT)
		harness.wait_phase(Rr3EdWordsScreen.Phase.PART)
		runner.assert_true(screen.board.focused == Rr3EdWordsBoard.NO_FOCUS and not screen.sound_channel().is_playing_key(expected), "input stops the line and is dropped")
		harness.finishes_sounds = true
		harness.played.clear()
		harness.to_phrases()
		harness.click_row(0)
		harness.wait_phase(Rr3EdWordsScreen.Phase.PART)
		runner.assert_true(not harness.played.has(first) and not harness.played.has(last), "the line plays once per entry")
	harness.stop()

func _praise_entered(harness: Harness) -> bool:
	harness.to_page(0)
	harness.press(KEY_ENTER)
	if harness.step_until(func(): return not harness.module.flow.overlays().is_empty() or harness.screen().phase == Rr3EdWordsScreen.Phase.PRAISE, MOVIE_STEP_LIMIT) < 0:
		return false
	return true

func _test_earned_story(runner: Node) -> void:
	var harness = _start(runner, 1, EARNED_ROUNDS)
	var session = harness.module.session
	runner.assert_true(_praise_entered(harness), "a 10 point story is rewarded")
	var screen = harness.screen()
	var story: Dictionary = session.story(PROFILE_NAME, ED_WORDS)
	runner.assert_true(session.is_finished(PROFILE_NAME, ED_WORDS) and story.get("text", "") == screen.rules.plain_story(), "the plain story is saved")
	runner.assert_true(session.round_count(PROFILE_NAME, ED_WORDS) == EARNED_ROUNDS + 1 and screen.frame.tokens.size() == EARNED_ROUNDS + 1, "the token is counted")
	runner.assert_true(not harness.module.flow.overlays().is_empty(), "the story earned dialog shows the first time")
	harness.module.flow.pop_overlay()
	harness.finishes_sounds = false
	harness.wait_phase(Rr3EdWordsScreen.Phase.PRAISE)
	var pose = screen.rabbit.actor.track_index - Rr3Assets.ED_WORDS_PRAISE_TRACK_BASES[1]
	runner.assert_true(pose >= 0 and pose < 4, "a praise pose of the level talks")
	var word = screen.board.praise_word.cel
	var clip = Rr3Assets.ed_words_voice(Rr3Assets.ED_WORDS_PRAISE_VOICE_IDS[word])
	harness.step(1)
	runner.assert_true(screen.board.bubble.visible and screen.frame.prompt_index == Rr3Assets.ED_WORDS_PROMPT_CLOSE and screen.sound_channel().is_playing_key(clip), "the praise word, prompt 7, and clip show")
	harness.press(KEY_ENTER)
	harness.click_rect(Rr3Assets.ED_WORDS_CLOSE_RECTS[0])
	runner.assert_true(screen.phase == Rr3EdWordsScreen.Phase.PRAISE and screen.sound_channel().is_playing_key(clip), "praise talk cannot be skipped")
	harness.finishes_sounds = true
	harness.wait_phase(Rr3EdWordsScreen.Phase.FEEDBACK)
	harness.press(KEY_ENTER)
	runner.assert_true(harness.wait_phase(Rr3EdWordsScreen.Phase.PART), "the next story starts after the praise")
	runner.assert_true(screen.board.praise_word == null and screen.rabbit.actor == null and screen.rules.points == 0, "the praise is cleared")
	runner.assert_true(_praise_entered(harness) and harness.module.flow.overlays().is_empty(), "the story earned dialog shows once")
	harness.stop()

func _test_discarded_story(runner: Node) -> void:
	var harness = _start(runner)
	harness.to_page(2)
	harness.press(KEY_ENTER)
	harness.wait_phase(Rr3EdWordsScreen.Phase.PART)
	var session = harness.module.session
	runner.assert_true(not session.is_finished(PROFILE_NAME, ED_WORDS) and session.round_count(PROFILE_NAME, ED_WORDS) == 0 and session.story(PROFILE_NAME, ED_WORDS).is_empty(), "under 10 points saves nothing")
	harness.stop()

func _test_praise_voice_off(runner: Node) -> void:
	var harness = _start(runner, 0, 0, true, false)
	_praise_entered(harness)
	harness.module.flow.pop_overlay()
	harness.played.clear()
	runner.assert_true(harness.wait_phase(Rr3EdWordsScreen.Phase.FEEDBACK), "voice off praise waits for input")
	runner.assert_true(harness.played.has(harness.effect(Rr3Assets.ED_WORDS_EFFECT_BUBBLE)) and not harness.played.any(func(key): return key.begins_with(Rr3Assets.ED_WORDS_VOICE_CONTAINER + ":")), "voice off praise plays effect 12 only")
	harness.press(KEY_ESCAPE)
	runner.assert_true(harness.step_until(func(): return harness.module.flow.base_screen() is Rr3MainMenuScreen, STEP_LIMIT) >= 0, "Escape leaves from praise")
	harness.stop()

func _test_deadline(runner: Node) -> void:
	for level in Rr3Assets.ED_WORDS_DEADLINE_MOVIES.size():
		var harness = _start(runner, level, Rr3EdWordsRules.ROUNDS_PER_DEADLINE - 1)
		harness.module.session.set_second_instruction_mask(PROFILE_NAME, ALL_INSTRUCTIONS_SEEN)
		_praise_entered(harness)
		harness.wait_phase(Rr3EdWordsScreen.Phase.FEEDBACK)
		harness.press(KEY_ENTER)
		runner.assert_true(harness.step_until(func(): return _movies(harness) != null and not _movies(harness).movie_actors.is_empty(), STEP_LIMIT) >= 0, "the seventh token starts the deadline")
		var next = Rr3EdWordsRules.next_level(level)
		runner.assert_true(harness.module.level(ED_WORDS) == next and harness.module.session.round_count(PROFILE_NAME, ED_WORDS) == 0, "the level and counter are saved")
		var parts: Array = Rr3Assets.ED_WORDS_DEADLINE_MOVIES[level]
		var scenes_seen = []
		var reached = harness.step_until(func():
			var movies = _movies(harness)
			if movies != null and not movies.scene.is_empty() and not scenes_seen.has(movies.scene):
				scenes_seen.append(movies.scene)
			return harness.screen() != null and harness.screen().phase != Rr3EdWordsScreen.Phase.BUSY, MOVIE_STEP_LIMIT * parts.size()) >= 0
		runner.assert_true(reached and scenes_seen == parts, "deadline variant %d plays every part, then the board" % (level + 1))
		runner.assert_true(harness.screen().rules.level == next and harness.screen().phase == Rr3EdWordsScreen.Phase.PART, "the board is at the new level without the line")
		harness.stop()

func _test_deadline_skips(runner: Node) -> void:
	var harness = _start(runner)
	harness.module.show_ed_words_deadline(0)
	harness.step_until(func(): return _movies(harness) != null and not _movies(harness).movie_actors.is_empty(), STEP_LIMIT)
	var first: Dictionary = _movies(harness).scene
	runner.assert_true(_movies(harness).loop_actor != null, "the backdrop loop runs under part 1")
	harness.press(KEY_ENTER)
	harness.step(2)
	runner.assert_true(_movies(harness).scene != first and _movies(harness).loop_actor == null, "Enter skips to part 2")
	harness.press(KEY_SPACE)
	runner.assert_true(harness.step_until(func(): return harness.screen() != null, STEP_LIMIT) >= 0, "Space ends the movie")
	harness.stop()
	for exit_kind in ["Escape", "back region"]:
		harness = _start(runner)
		harness.module.show_ed_words_deadline(0)
		harness.step_until(func(): return _movies(harness) != null, STEP_LIMIT)
		if exit_kind == "Escape":
			harness.press(KEY_ESCAPE)
		else:
			harness.click_rect(Rr3Assets.ACTIVITY_BACK_RECT)
		runner.assert_true(harness.step_until(func(): return harness.module.flow.base_screen() is Rr3MainMenuScreen, STEP_LIMIT) >= 0, exit_kind + " leaves the deadline")
		harness.stop()
