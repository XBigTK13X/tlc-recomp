extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const MirrorTests = preload("res://testing/suites/rrs_mirror_tests.gd")

const SAVE_DIRECTORY = "user://test_rrs_mirror_part_two/"
const CLIP_LIMIT = 40
const OPEN_CEL = 2
const CLOSED_CEL = 0
const HELPER_MILLISECONDS = 500

static func run(runner: Node) -> void:
	if not FileAccess.file_exists(MirrorTests.PACK_PATH):
		print("SKIP: no retail pack at " + MirrorTests.PACK_PATH)
		return
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var harness = MirrorTests.Harness.new()
	harness.attach(runner, "rrs", ShellTestSupport.SharedPacks.open_path(MirrorTests.PACK_PATH), SAVE_DIRECTORY, RrsAssets.NATIVE_SIZE)
	harness.module = RrsModule.new()
	harness.start_module()
	_test_openings(runner, harness)
	_test_demonstration_cues(runner, harness)
	_test_demonstration_ends(runner, harness)
	_test_explanation(runner, harness)
	_test_explanation_keys(runner, harness)
	_test_idle(runner, harness)
	_test_music(runner, harness)
	_test_overlays(runner, harness)
	harness.stop()
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)

static func _cel(actor: TlcActor) -> int:
	return actor.picture().shown_event.code

static func _sounds(entries: Array) -> Array:
	return entries.filter(func(entry): return entry.has("sound")).map(func(entry): return str(entry.sound))

static func _next_clip(harness: MirrorTests.Harness) -> void:
	harness.finish_voices()
	harness.run_milliseconds(MirrorTests.STEP_MILLISECONDS)

static func _hear_all(harness: MirrorTests.Harness, watched: Callable = Callable()) -> Array:
	var queue = harness.screen().talker.line_queue
	var heard: Array = []
	for ii in CLIP_LIMIT:
		if not queue.is_running():
			break
		heard.append(queue.current_key)
		if watched.is_valid():
			watched.call()
		_next_clip(harness)
	return heard

static func _start(harness: MirrorTests.Harness, level: int, finished: int = 1) -> RrsMirrorScreen:
	harness.enter_level(level, finished)
	harness.run_milliseconds(RrsMirrorScreen.STEP_MILLISECONDS + 2 * MirrorTests.STEP_MILLISECONDS)
	return harness.screen()

static func _test_openings(runner: Node, harness: MirrorTests.Harness) -> void:
	for level in MirrorTests.LEVEL_COUNT:
		for finished in [0, 1]:
			harness.enter_level(level, finished)
			var screen = harness.screen()
			var demonstrated = finished == 0 and level in RrsMirrorRules.DEMONSTRATION_LEVELS
			runner.assert_eq(screen.talker.demonstrating, demonstrated, "level %d finished %d demonstration" % [level, finished])
			runner.assert_eq(screen.board.buttons_on, not demonstrated, "level %d finished %d buttons" % [level, finished])
			runner.assert_eq(screen.board.sentence.drawn_cels.is_empty(), demonstrated, "level %d finished %d sentence" % [level, finished])
			screen.step_timer.restart()
			harness.run_milliseconds(RrsMirrorScreen.STEP_MILLISECONDS)
			runner.assert_true(not screen.talker.line_queue.is_running(), "no line before the first step")
			harness.run_milliseconds(MirrorTests.STEP_MILLISECONDS)
			var lists: Array = screen.table.opening_lines if finished == 0 else screen.table.returning_lines
			runner.assert_eq(screen.talker.line_queue.current_key, _sounds(lists[level])[0], "level %d finished %d opening line at the first step" % [level, finished])

static func _test_demonstration_cues(runner: Node, harness: MirrorTests.Harness) -> void:
	for level in [0, 4]:
		var screen = _start(harness, level, 0)
		var board = screen.board
		var pictures: Array = []
		var pointed: Array = []
		var answerable: Array = []
		var watch = func():
			if screen.talker.demonstrating:
				if pictures.is_empty() or pictures.back() != board.demonstration.event_index:
					pictures.append(board.demonstration.event_index)
				var lit = [board.left_button.event_index, board.right_button.event_index]
				if RrsMirrorBoard.EVENT_READY in lit and (pointed.is_empty() or pointed.back() != lit):
					pointed.append(lit)
			else:
				answerable.append(board.buttons_on)
		var heard = _hear_all(harness, watch)
		runner.assert_eq(heard, _sounds(screen.table.opening_lines[level]), "level %d demonstration is heard whole" % level)
		var expected = [1, 2, 3] if level == 0 else [1, 2, 3, 4]
		runner.assert_true(pictures.size() >= 2 and pictures.all(func(picture): return picture in expected) and pictures.back() == expected.back(), "level %d demonstration pictures %s" % [level, pictures])
		var ready = RrsMirrorBoard.EVENT_READY
		var dim = RrsMirrorBoard.EVENT_DIM
		runner.assert_eq(pointed, [[ready, dim], [dim, ready]], "level %d points left then right" % level)
		runner.assert_true(not answerable.is_empty() and answerable.all(func(on): return on), "level %d takes an answer while the list goes on" % level)

static func _test_demonstration_ends(runner: Node, harness: MirrorTests.Harness) -> void:
	for way in ["click", "helper", "arrow"]:
		var screen = _start(harness, 0, 0)
		if way == "arrow":
			harness.press(KEY_LEFT)
		else:
			harness.click(MirrorTests.HELPER_SPOT if way == "helper" else MirrorTests.OUTSIDE_SPOT)
		harness.run_milliseconds(500)
		runner.assert_true(harness.screen() == screen and not screen.talker.demonstrating and not screen.talker.explaining, "a %s ends the demonstration" % way)
		runner.assert_true(screen.board.buttons_on and not screen.board.sentence.drawn_cels.is_empty(), "the sentence and buttons appear after a %s" % way)
		runner.assert_true(screen.round_state.answers_given == 0 and not screen.talker.line_queue.is_running(), "a %s answers nothing and drops the list" % way)
	var screen = _start(harness, 1)
	harness.click(MirrorTests.REST_SPOT)
	runner.assert_true(screen.talker.line_queue.is_running(), "a click on the rest region stops no line")
	harness.press(KEY_A)
	runner.assert_true(not screen.talker.line_queue.is_running(), "a key stops the line")

static func _test_explanation(runner: Node, harness: MirrorTests.Harness) -> void:
	var screen = _start(harness, 0)
	var talker = screen.talker
	var board = screen.board
	var answer_is_left = harness.is_right_left()
	var section = screen.round_state.section()
	var shown: Array = []
	for visit in ["first", "later"]:
		var left = answer_is_left == (visit == "first")
		harness.click(MirrorTests.HELPER_SPOT)
		var lists: Dictionary = screen.table.explain_left if left else screen.table.explain_right
		runner.assert_true(talker.explaining and not board.buttons_on, "the helper opens and turns the buttons off")
		var watch = func():
			var picture = board.left_picture if left else board.right_picture
			shown.append(not picture.drawn_cels.is_empty())
		var heard = _hear_all(harness, watch)
		runner.assert_eq(heard, _sounds(lists[visit][0]), "the %s explanation" % visit)
		runner.assert_true(shown.back(), "the %s explanation shows its picture" % visit)
		runner.assert_true(talker.explaining, "the picture stays after the lines")
		harness.run_milliseconds(HELPER_MILLISECONDS)
		runner.assert_eq(_cel(board.helper), OPEN_CEL, "the helper looks open")
		harness.run_milliseconds(RrsMirrorTalker.IDLE_MILLISECONDS)
		runner.assert_eq(talker.line_queue.current_key, _sounds(screen.table.explanation_waits)[0], "the waiting line after the idle time")
		harness.click(MirrorTests.OUTSIDE_SPOT)
		harness.run_milliseconds(HELPER_MILLISECONDS)
		runner.assert_true(harness.screen() == screen and not talker.explaining and board.buttons_on, "a click outside closes it and stays")
		runner.assert_eq(_cel(board.helper), CLOSED_CEL, "the helper is closed again")
	runner.assert_eq([screen.round_state.section(), screen.round_state.earned], [section, 0], "an explanation costs nothing")

static func _test_explanation_keys(runner: Node, harness: MirrorTests.Harness) -> void:
	var screen = _start(harness, 0, 0)
	var talker = screen.talker
	var answer_is_left = harness.is_right_left()
	for left in [answer_is_left, not answer_is_left]:
		harness.press(KEY_F1)
		harness.run_milliseconds(500)
		var lists: Dictionary = screen.table.explain_left if left else screen.table.explain_right
		var visit = "first" if left == answer_is_left else "later"
		runner.assert_true(talker.explaining and not talker.demonstrating, "F1 opens the explanation")
		runner.assert_eq(talker.line_queue.current_key, _sounds(lists[visit][0])[0], "F1 opens the %s kind" % ("left" if left else "right"))
		runner.assert_eq(_cel(screen.board.helper), OPEN_CEL, "the helper looks open after F1")
	harness.press(KEY_LEFT)
	runner.assert_true(not talker.explaining and screen.round_state.answers_given == 0, "an arrow only closes it")

static func _test_idle(runner: Node, harness: MirrorTests.Harness) -> void:
	var heard: Array = []
	for visit in 2:
		var screen = _start(harness, 1) if visit == 0 else null
		if visit == 1:
			harness.click(MirrorTests.OUTSIDE_SPOT)
			harness.step(2)
			harness.open_board()
			harness.run_milliseconds(500)
			screen = harness.screen()
		_hear_all(harness)
		harness.run_milliseconds(RrsMirrorTalker.IDLE_MILLISECONDS - 500)
		runner.assert_true(not screen.talker.line_queue.is_running(), "no idle line before 60 s")
		harness.run_milliseconds(1000)
		heard.append(screen.talker.line_queue.current_key)
	var lists: Array = harness.screen().table.idle_lines
	var firsts = lists.map(func(entries): return _sounds(entries)[0])
	runner.assert_true(heard[0] != heard[1] and heard[0] in firsts and heard[1] in firsts, "the idle lists take turns over visits, %s" % [heard])
	var screen = _start(harness, 1)
	_hear_all(harness)
	harness.module.show_screen("options")
	harness.step(2)
	harness.run_milliseconds(2 * RrsMirrorTalker.IDLE_MILLISECONDS)
	runner.assert_true(not screen.talker.line_queue.is_running() and screen.talker.idle_milliseconds < 1000, "the idle time stands still under an overlay")
	harness.module.close_overlay()
	harness.step(2)

static func _test_music(runner: Node, harness: MirrorTests.Harness) -> void:
	for level in [0, 2, 4, 8]:
		var screen = _start(harness, level)
		runner.assert_true(not screen.talker.music_started, "level %d no music during the first list" % level)
		_hear_all(harness)
		var player = harness.host.use_music_player()
		runner.assert_true(screen.talker.music_started, "level %d music after the first list" % level)
		runner.assert_eq(screen.talker._music_key, str(screen.table.levels[level].music), "level %d music by level" % level)
		runner.assert_true(player.current_key() == str(screen.table.levels[level].music) and player.is_looping() and not player.is_paused(), "level %d music loops" % level)
	harness.module.toggle_music()
	runner.assert_true(harness.host.use_music_player().is_paused(), "the music setting turns it off")
	harness.module.toggle_music()
	var played = harness.module.sound_handles.keys()
	harness.click(MirrorTests.OUTSIDE_SPOT)
	harness.step(2)
	runner.assert_true(harness.on_hall() and harness.host.use_music_player().is_idle(), "the music is gone in the hall")
	runner.assert_true(played.all(func(key): return not harness.module.sound_handles.has(key) or str(key).begins_with("LLSPCH:")), "board sounds stop on leaving")

static func _test_overlays(runner: Node, harness: MirrorTests.Harness) -> void:
	var screen = _start(harness, 1)
	var key = screen.talker.line_queue.current_key
	harness.module.show_screen("quit_question")
	harness.step(2)
	runner.assert_true(screen.talker.line_queue.is_suspended(), "an overlay suspends the line")
	harness.module.close_overlay()
	harness.step(2)
	harness.run_milliseconds(MirrorTests.STEP_MILLISECONDS)
	runner.assert_eq(screen.talker.line_queue.current_key, key, "the line goes on afterwards")
