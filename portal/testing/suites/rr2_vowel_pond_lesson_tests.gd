extends "res://testing/suites/rr2_vowel_pond_test_support.gd"

const ErrorCounter = preload("res://testing/suites/error_counter.gd")
const MAIN_MENU_SCREEN = "res://game/rr2/screen/rr2_main_menu_screen.gd"

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	var counter = ErrorCounter.new()
	OS.add_logger(counter)
	_test_title(runner)
	_test_lessons(runner)
	_test_lesson_flag(runner)
	_test_lesson_skips(runner)
	_test_help(runner)
	_test_fish_click(runner)
	_test_praise(runner)
	_test_gem_face(runner)
	_test_face_blink(runner)
	await runner.get_tree().process_frame
	OS.remove_logger(counter)
	var errors = counter.messages.filter(func(message): return not message.begins_with("FAIL: "))
	runner.assert_true(errors.is_empty(), "Vowel Pond lessons log no errors " + str(errors))

func _teach(runner: Node, level: int) -> Harness:
	return _enter(runner, level, 0, 0, true, false)

func _heard(harness: Harness, level: int) -> bool:
	var flags = harness.module.session.activity_flags(PROFILE_NAME, ACTIVITY, level)
	return flags & Rr2VowelPondScreen.LESSON_HEARD_FLAG != 0

func _idle(harness: Harness) -> bool:
	return _wait(harness, func(): return harness.screen().phase == Rr2VowelPondScreen.Phase.IDLE)

func _test_title(runner: Node) -> void:
	var harness = _enter(runner, 0, 0, 0, true, true, false)
	var screen = harness.screen()
	var shown = screen.phase == Rr2VowelPondScreen.Phase.TITLE and harness.module.stage.background_key == Rr2Assets.VOWEL_POND_INTRO_BACKGROUND and harness.module.stage.palette_key == Rr2Assets.VOWEL_POND_INTRO_PALETTE
	runner.assert_true(shown and _requested(harness, Rr2Assets.VOWEL_POND_TITLE_SOUND), "entry shows the title intro with its sound")
	var advanced = _wait(harness, func(): return screen.phase != Rr2VowelPondScreen.Phase.TITLE)
	runner.assert_true(advanced and harness.module.stage.background_key == Rr2Assets.VOWEL_POND_PLAY_BACKGROUNDS[0], "the title intro leads to the play screen")
	harness.stop()
	for use_key in [true, false]:
		harness = _enter(runner, 0, 0, 0, true, true, false)
		if use_key:
			harness.press(KEY_ENTER)
		else:
			harness.click(Vector2(10, 10))
		harness.step()
		runner.assert_true(harness.screen().phase != Rr2VowelPondScreen.Phase.TITLE and harness.screen().board != null, "Enter and a click skip the title")
		harness.stop()
	harness = _enter(runner, 0, 0, 0, true, true, false)
	harness.press(KEY_ESCAPE)
	harness.step()
	runner.assert_true(harness.base_script() == MAIN_MENU_SCREEN, "Escape leaves from the title")
	harness.stop()

func _test_lessons(runner: Node) -> void:
	for level in Rr2Assets.ACTIVITY_LEVEL_COUNT:
		var harness = _teach(runner, level)
		var screen = harness.screen()
		var group = screen.rules.group
		var sides = screen.board.side_count
		var blinked = [false, false]
		var counted = [0]
		var watch = func():
			for ii in sides:
				blinked[ii] = blinked[ii] or screen.board.blink_labels[ii].is_active()
			counted[0] = maxi(counted[0], screen.rules.try_count + screen.rules.correct_count + screen.rules.left_words.size() + screen.rules.right_words.size())
			return screen.phase == Rr2VowelPondScreen.Phase.IDLE
		var taught = screen.phase == Rr2VowelPondScreen.Phase.TEACHING and _heard(harness, level)
		var done = _wait(harness, watch)
		runner.assert_true(taught and done and _in_order(harness.played, Rr2Assets.VOWEL_POND_LESSON_SPEECH[level]), "the first visit runs the lesson in order at level " + str(level + 1))
		runner.assert_true(screen.rules.group == group and screen.swimmers.fish != null and counted[0] == 0, "the lesson ends in a fresh round of the same group and counts nothing at level " + str(level + 1))
		var normal = _shown(screen.board.blink_labels) == 0 and _shown(screen.board.labels) == sides
		runner.assert_true(blinked[0] and blinked[1] == (sides == 2) and normal, "labels blink during the lesson and are normal after at level " + str(level + 1))
		harness.stop()

func _test_lesson_flag(runner: Node) -> void:
	var harness = _teach(runner, 0)
	harness.press(KEY_ESCAPE)
	harness.step()
	runner.assert_true(harness.base_script() == MAIN_MENU_SCREEN, "Escape leaves from the lesson")
	harness.played = []
	harness.module.show_activity(ACTIVITY)
	harness.step()
	harness.press(KEY_ENTER)
	harness.step()
	runner.assert_true(harness.screen().phase != Rr2VowelPondScreen.Phase.TEACHING and not harness.screen().long_praise_due, "the flag stops a second lesson")
	harness.stop()
	harness = _enter(runner, 0, 0, 0, false, false)
	var skipped = _idle(harness) and not _requested(harness, Rr2Assets.VOWEL_POND_LESSON_SPEECH[0][0])
	runner.assert_true(skipped and not _heard(harness, 0), "speech off skips the lesson and leaves the flag clear")
	harness.stop()

func _test_lesson_skips(runner: Node) -> void:
	var harness = _teach(runner, 0)
	var screen = harness.screen()
	var group = screen.rules.group
	harness.press(KEY_ENTER)
	var announced = _wait(harness, func(): return screen.phase == Rr2VowelPondScreen.Phase.ANNOUNCING)
	runner.assert_true(announced and screen.rules.group == group, "an early skip announces a normal round")
	harness.stop()
	harness = _teach(runner, 0)
	screen = harness.screen()
	var demonstrating = _wait(harness, func(): return screen.board.toss.is_active())
	harness.click(Vector2(10, 10))
	announced = _wait(harness, func(): return screen.phase == Rr2VowelPondScreen.Phase.ANNOUNCING)
	runner.assert_true(demonstrating and announced and not screen.board.toss.is_active() and screen.rules.try_count == 0, "a skip during the demo catch starts a normal round")
	harness.stop()
	harness = _teach(runner, 0)
	screen = harness.screen()
	var farewell = _wait(harness, func(): return harness.host.sound.is_playing_key(Rr2Assets.VOWEL_POND_LESSON_SPEECH[0][5]) or harness.played.has(Rr2Assets.VOWEL_POND_LESSON_SPEECH[0][5]))
	var words = screen.rules.fish.map(func(fish): return fish.word)
	harness.press(KEY_ENTER)
	runner.assert_true(farewell and screen.phase == Rr2VowelPondScreen.Phase.ANNOUNCING and screen.rules.fish.map(func(fish): return fish.word) == words, "a late skip keeps the new round")
	harness.stop()
	harness = _teach(runner, 3)
	screen = harness.screen()
	harness.press(KEY_ENTER)
	runner.assert_true(_idle(harness) and screen.swimmers.fish != null and not screen.hotspots.has_spot(Rr2VowelPondScreen.SKIP_SPOT), "skipping at level 4 leaves a fish")
	harness.stop()

func _test_help(runner: Node) -> void:
	for use_key in [true, false]:
		var harness = _start(runner, 0)
		var screen = harness.screen()
		harness.played = []
		var match_key = Rr2Assets.vowel_pond_sound(screen.rules.first_match_from_current().sound_id)
		if use_key:
			harness.press(KEY_R)
		else:
			harness.click(_point(Rr2Assets.VOWEL_POND_RABBIT_SPOT))
		var teaching = screen.phase == Rr2VowelPondScreen.Phase.TEACHING
		var done = _idle(harness)
		runner.assert_true(teaching and done and _in_order(harness.played, Rr2Assets.VOWEL_POND_REPEAT_HELP_SPEECH[0] + [match_key]), "R and a rabbit click run the instructions again")
		harness.stop()
	var cases = [[0, -1, Rr2Assets.VOWEL_POND_SHORT_HELP_SPEECH], [1, -1, Rr2Assets.VOWEL_POND_LONG_HELP_SPEECH], [2, 0, Rr2Assets.VOWEL_POND_SHORT_HELP_SPEECH], [2, 5, Rr2Assets.VOWEL_POND_LONG_HELP_SPEECH], [3, -1, Rr2Assets.VOWEL_POND_PAIR_HELP_SPEECH]]
	for case in cases:
		var harness = _start(runner, case[0])
		var screen = harness.screen()
		if case[1] >= 0:
			screen.rules.group = case[1]
		harness.played = []
		screen.play_help()
		var teaching = screen.phase == Rr2VowelPondScreen.Phase.TEACHING
		var done = _idle(harness)
		runner.assert_true(teaching and done and screen.swimmers.fish != null and _in_order(harness.played, case[2]), "panel help at level " + str(case[0] + 1) + " group " + str(case[1]))
		harness.stop()

func _test_fish_click(runner: Node) -> void:
	var harness = _start(runner, 3)
	harness.played = []
	harness.click(_point(Rr2Assets.VOWEL_POND_FISH_SPOT))
	var requested = _requested(harness, Rr2Assets.VOWEL_POND_FISH_CLICK_SPEECH)
	runner.assert_true(requested and _idle(harness) and harness.screen().rules.try_count == 0, "the fish click at level 4 explains without netting")
	harness.stop()

func _test_praise(runner: Node) -> void:
	for level in [0, 3]:
		var harness = _teach(runner, level)
		_ready(harness)
		var screen = harness.screen()
		var first = Rr2Assets.VOWEL_POND_FIRST_PRAISE_SPEECH if level == 0 else Rr2Assets.VOWEL_POND_FIRST_PAIR_PRAISE_SPEECH
		harness.played = []
		var caught = _catch_round(harness)
		runner.assert_true(caught and _in_order(harness.played, first), "the first praise after a lesson is the long form at level " + str(level + 1))
		_ready(harness)
		harness.played = []
		caught = _catch_round(harness)
		var praises = Rr2Assets.VOWEL_POND_PRAISE_SPEECH + [Rr2Assets.VOWEL_POND_PAIR_PRAISE_SPEECH]
		var heard = praises.filter(func(key): return harness.played.has(key))
		runner.assert_true(caught and heard.size() == 1 and not harness.played.has(first[1]) and screen.rules.item_count == (2 if level == 0 else 4), "later praise is a single short line at level " + str(level + 1))
		harness.stop()

func _test_gem_face(runner: Node) -> void:
	var harness = _start(runner, 0, 9, 0)
	var screen = harness.screen()
	for ii in 2:
		_catch(harness, true)
	_catch(harness, true)
	var talked = _wait(harness, func(): return _requested(harness, Rr2Assets.VOWEL_POND_FULL_SHORE_SPEECH) and screen.board.face(Rr2VowelPondBoard.Face.TALK).is_active())
	runner.assert_true(talked, "the rabbit talks through the full shore line")
	harness.stop()

func _test_face_blink(runner: Node) -> void:
	var harness = _start(runner, 3)
	var face = harness.screen().board.face(Rr2VowelPondBoard.Face.BLINK)
	var blinked = _wait(harness, func(): return face.state == TlcActor.ActorState.PLAYING)
	var rested = _wait(harness, func(): return face.state != TlcActor.ActorState.PLAYING)
	harness.step()
	runner.assert_true(blinked and rested and face.is_active(), "the idle face blinks and stays shown")
	harness.stop()
