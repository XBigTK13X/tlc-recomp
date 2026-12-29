extends "res://testing/suites/rr3_whats_the_scoop_tests.gd"

const LONG_LIMIT = 4000
const MOVIES_SCREEN = "res://game/rr3/whats_the_scoop/scoop_movies.gd"

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	var counter = ErrorCounter.new()
	OS.add_logger(counter)
	_test_song_loop(runner)
	_test_intro(runner)
	_test_demo(runner)
	_test_typing_song(runner)
	_test_characters_stay(runner)
	_test_award(runner)
	_test_deadline(runner)
	await runner.get_tree().process_frame
	OS.remove_logger(counter)
	var errors = counter.messages.filter(func(message): return not message.begins_with("FAIL: "))
	runner.assert_true(errors.is_empty(), "What's the Scoop part two logs no errors " + str(errors))

func _movies(harness: Harness) -> Rr3ScoopMovies:
	return harness.module.flow.base_screen() as Rr3ScoopMovies

func _song(harness: Harness) -> String:
	return harness.host.use_music_player().current_key()

func _wait(harness: Harness, condition: Callable) -> bool:
	return harness.step_until(condition, LONG_LIMIT) >= 0

func _movie_shows(harness: Harness, sheet_key: String) -> bool:
	var movies = _movies(harness)
	return movies != null and movies.movie.any(func(actor): return actor.sheet.key == sheet_key)

func _enter_intro(runner: Node, level: int = 0) -> Harness:
	var harness = _start(runner, level)
	harness.module.show_activity(SCOOP)
	_wait(harness, func(): return _movie_shows(harness, Rr3Assets.SCOOP_INTRO_FIRST_MOVIE))
	return harness

func _leaves(runner: Node, harness: Harness, label: String) -> void:
	harness.press(KEY_ESCAPE)
	_wait(harness, func(): return harness.base_script() == MAIN_MENU_SCREEN)
	runner.assert_true(harness.base_script() == MAIN_MENU_SCREEN and _song(harness) != Rr3Assets.SCOOP_MUSIC, "Escape leaves " + label)

func _test_song_loop(runner: Node) -> void:
	var harness = _start(runner)
	var music = harness.host.use_music_player()
	music.stop()
	var finished: Array = []
	music.finished.connect(func(_handle, key): finished.append(key))
	var handle = music.play(Rr3Assets.SCOOP_TYPING_MUSIC, true)
	music.player.finished.emit()
	runner.assert_true(music.is_looping() and music.is_active(handle) and finished.is_empty(), "a looped song replays at its end")
	music.stop()
	runner.assert_true(music.is_idle() and finished == [Rr3Assets.SCOOP_TYPING_MUSIC], "stop ends a looped song")
	harness.stop()

func _test_intro(runner: Node) -> void:
	var harness = _enter_intro(runner)
	runner.assert_true(harness.module.stage.palette_key == Rr3Assets.SCOOP_INTRO_FIRST_PALETTE and harness.module.stage.background_key == Rr3Assets.SCOOP_INTRO_FIRST_BACKGROUND, "the intro opens on its picture")
	runner.assert_true(_song(harness) != Rr3Assets.SCOOP_MUSIC, "part one has no song")
	harness.press(KEY_ENTER)
	_wait(harness, func(): return _movie_shows(harness, Rr3Assets.SCOOP_MOVIE_VARIANTS[0]))
	runner.assert_true(_movie_shows(harness, Rr3Assets.SCOOP_MOVIE_FRAME) and _song(harness) == Rr3Assets.SCOOP_MUSIC and not harness.host.use_music_player().is_looping(), "part two plays the first movie with the song once")
	_wait(harness, func(): return _movies(harness) == null or _movies(harness).variant != 0)
	var movies = _movies(harness)
	runner.assert_true(movies != null and movies.variant >= 1 and movies.variant <= 2, "a second movie follows")
	harness.press(KEY_SPACE)
	_wait(harness, func(): return harness.screen() != null and harness.screen().demo != null)
	runner.assert_true(harness.screen() != null and _song(harness) == Rr3Assets.SCOOP_TYPING_MUSIC, "a skip ends the intro and the demo starts")
	harness.stop()
	harness = _enter_intro(runner)
	harness.press(KEY_SPACE)
	_wait(harness, func(): return harness.screen() != null)
	runner.assert_true(harness.screen() != null and _song(harness) != Rr3Assets.SCOOP_MUSIC, "Space skips the whole intro")
	harness.stop()
	harness = _enter_intro(runner)
	harness.click(Vector2(256, 192))
	_wait(harness, func(): return _movie_shows(harness, Rr3Assets.SCOOP_MOVIE_FRAME))
	runner.assert_true(_movie_shows(harness, Rr3Assets.SCOOP_MOVIE_FRAME), "a click goes to part two")
	_leaves(runner, harness, "part two")
	harness.stop()
	harness = _enter_intro(runner)
	_leaves(runner, harness, "part one")
	runner.assert_true(not harness.host.text_entry_active, "no text entry is requested")
	harness.stop()

func _test_demo(runner: Node) -> void:
	var harness = _start(runner)
	harness.module.show_scoop_board()
	_wait(harness, func(): return harness.screen() != null and harness.screen().demo != null)
	var screen = harness.screen()
	harness.press(KEY_ENTER)
	harness.press(KEY_SPACE)
	harness.click(Vector2(256, 192))
	runner.assert_true(screen.demo != null and screen.rules.phrase == null and _song(harness) == Rr3Assets.SCOOP_TYPING_MUSIC, "only Escape interrupts the demo")
	harness.wait_phase(Rr3ScoopScreen.Phase.WAITING)
	_wait(harness, func(): return screen.phase == Rr3ScoopScreen.Phase.WAITING)
	runner.assert_true(screen.demo == null and screen.rules.phrase != null, "the round follows the demo")
	var previous = screen.get_instance_id()
	harness.module.restart_activity(SCOOP)
	_wait(harness, func(): return harness.screen() != null and harness.screen().get_instance_id() != previous and harness.screen().rules.phrase != null)
	runner.assert_true(harness.screen().demo == null, "a restart has no demo")
	harness.stop()

func _test_typing_song(runner: Node) -> void:
	var harness = _start(runner)
	harness.wait_phase(Rr3ScoopScreen.Phase.WAITING)
	runner.assert_true(_song(harness) == Rr3Assets.SCOOP_TYPING_MUSIC and harness.host.use_music_player().is_looping(), "the typing song loops while waiting")
	harness.click_rect(Rr3Assets.SCOOP_DESK_RECTS[harness.wrong_desk()])
	harness.step(2)
	runner.assert_true(_song(harness) == "", "a wrong answer stops the song")
	harness.wait_phase(Rr3ScoopScreen.Phase.DIALOG)
	harness.press(KEY_ENTER)
	harness.wait_phase(Rr3ScoopScreen.Phase.WAITING)
	runner.assert_true(_song(harness) == Rr3Assets.SCOOP_TYPING_MUSIC, "the song restarts after the dialog")
	_leaves(runner, harness, "the board")
	runner.assert_true(_song(harness) != Rr3Assets.SCOOP_TYPING_MUSIC, "leaving stops the typing song")
	harness.stop()

func _test_characters_stay(runner: Node) -> void:
	for sheet_key in Rr3Assets.SCOOP_RIGHT_REACTIONS:
		var sheet = TlcPack.open_path(PACK_PATH).sheet(sheet_key)
		var empty = sheet.track(0).filter(func(event): return event.is_cel() and sheet.cel_size(event.code) == Vector2i.ONE)
		runner.assert_true(empty.is_empty(), sheet_key + " has a picture for every frame")
	var harness = _start(runner)
	harness.wait_phase(Rr3ScoopScreen.Phase.WAITING)
	var screen = harness.screen()
	var board = screen.board
	var target: int = screen.rules.phrase.desk
	for desk in [harness.wrong_desk(1), harness.wrong_desk(2), target]:
		harness.click_rect(Rr3Assets.SCOOP_DESK_RECTS[desk])
		var missing: Array = []
		for ii in STEP_LIMIT:
			harness.step()
			if screen.phase == Rr3ScoopScreen.Phase.DIALOG:
				harness.press(KEY_ENTER)
			if screen.phase == Rr3ScoopScreen.Phase.WAITING:
				break
			for other in Rr3ScoopRules.DESK_COUNT:
				var sheets = [Rr3Assets.SCOOP_DESK_IDLES[other], Rr3Assets.SCOOP_RIGHT_REACTIONS[other], Rr3Assets.SCOOP_WRONG_REACTIONS[other]]
				if not screen.actors().any(func(actor): return sheets.has(actor.sheet.key) and not actor.drawn_cels.is_empty()):
					missing.append([ii, other])
			if board.plate != null and board.poses[Rr3ScoopBoard.RABBIT_POSE].drawn_cels.is_empty():
				missing.append([ii, Rr3ScoopBoard.RABBIT_POSE])
		runner.assert_true(missing.is_empty(), "every character stays on screen after picking desk " + str(desk) + " " + str(missing.slice(0, 5)))
	harness.stop()

func _test_award(runner: Node) -> void:
	var harness = _start(runner, 1, 2)
	harness.module.session.set_second_instruction_mask(PROFILE_NAME, 0)
	harness.wait_phase(Rr3ScoopScreen.Phase.WAITING)
	var screen = harness.screen()
	screen.rules.points = Rr3ScoopRules.ROUND_POINTS - 2
	harness.click_rect(Rr3Assets.SCOOP_DESK_RECTS[screen.rules.phrase.desk])
	runner.assert_true(harness.wait_sheet(Rr3Assets.ACTIVITY_AWARD_SHEETS[0]), "the award strip plays")
	var saved = _saved()
	var story_ids = harness.module.words().scoop_stories(1).map(func(story): return story.text_id)
	runner.assert_true(saved.is_finished(PROFILE_NAME, SCOOP) and story_ids.has(int(saved.story(PROFILE_NAME, SCOOP).get("text_id", -1))), "the story is saved before the award")
	runner.assert_true(saved.round_count(PROFILE_NAME, SCOOP) == 3 and _song(harness) == "", "the round is saved and the song stops")
	_wait(harness, func(): return screen.frame.tokens.size() == 3)
	runner.assert_true(screen.frame.tokens.back().position.x == Rr3Assets.ACTIVITY_TOKEN_SLIDE_START_X, "the new token starts at the right")
	harness.step(5)
	runner.assert_true(screen.frame.tokens.back().position.x == 48, "the token slides to its slot")
	runner.assert_true(harness.wait_sheet(Rr3Assets.ACTIVITY_AWARD_STAMPS[Rr3Assets.Activity.SCOOP]), "the stamp follows")
	runner.assert_true(harness.wait_sheet(Rr3Assets.ACTIVITY_AWARD_SHEETS[1]), "the shared animation follows the stamp")
	_wait(harness, func(): return harness.module.flow.top_screen() is Rr3InstructionDialog)
	runner.assert_true(harness.module.flow.top_screen() is Rr3InstructionDialog and screen.frame.meter_pieces.is_empty(), "the story earned dialog opens over an empty meter")
	harness.press(KEY_ENTER)
	harness.wait_phase(Rr3ScoopScreen.Phase.WAITING)
	_answer_round(harness)
	runner.assert_true(harness.module.flow.overlays().is_empty() and screen.frame.tokens.size() == 4, "the dialog shows once")
	harness.stop()

func _test_deadline(runner: Node) -> void:
	var harness = _start(runner, 1, Rr3ScoopRules.ROUNDS_PER_DEADLINE)
	_wait(harness, func(): return _movies(harness) != null and not _movies(harness).movie.is_empty())
	runner.assert_true(_saved().level(PROFILE_NAME, SCOOP) == 2 and _saved().round_count(PROFILE_NAME, SCOOP) == 0, "the deadline saves the new level first")
	runner.assert_true(_movies(harness).variant == 4 and _song(harness) == Rr3Assets.SCOOP_MUSIC, "level 1 ends with variant 4 and the song")
	harness.click(Vector2(400, 20))
	_wait(harness, func(): return harness.screen() != null and harness.screen().demo != null)
	runner.assert_true(harness.screen() != null and harness.screen().board.level == 2, "the demo follows at the new level")
	harness.stop()
	harness = _start(runner, Rr3Session.MAX_LEVEL, Rr3ScoopRules.ROUNDS_PER_DEADLINE)
	var seen: Array = []
	_wait(harness, func():
		var movies = _movies(harness)
		if movies != null and not movies.movie.is_empty() and not seen.has(movies.variant):
			seen.append(movies.variant)
		return harness.screen() != null and harness.screen().demo != null)
	runner.assert_true(seen == [0, 1, 2, 3, 4, 5], "the top level plays every movie " + str(seen))
	harness.stop()
	harness = _start(runner, 0, Rr3ScoopRules.ROUNDS_PER_DEADLINE)
	_wait(harness, func(): return harness.base_script() == MOVIES_SCREEN)
	_leaves(runner, harness, "the deadline")
	runner.assert_true(_saved().level(PROFILE_NAME, SCOOP) == 1, "Escape keeps the new level")
	harness.stop()
