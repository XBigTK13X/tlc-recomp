extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")

const SAVE_DIRECTORY = "user://test_rrf_picture_spelling/"
const PACK_PATH = "res://retail/rrf.tlczip"
const SEED = 11
const PLAYER_NAME = "Amy"
const SCREEN_NAME = "picture_spelling"
const TICK_LIMIT = 800
const IDLE_TICKS = 500
const CHANGE_TICKS = 2
const EMPTY_POINT = Vector2i(120, 10)
const PLATES = ["letter_1", "letter_2", "letter_3"]
const GREETING = RrfOutsideScreen.State.GREETING
const WAITING = RrfOutsideScreen.State.WAITING
const ANSWERING = RrfOutsideScreen.State.ANSWERING
const TALKING = RrfOutsideScreen.State.TALKING
const SOLVING = RrfOutsideScreen.State.SOLVING
const FAREWELL = RrfOutsideScreen.State.FAREWELL
const OVERLAY = RrfOutsideScreen.State.OVERLAY

class SyntheticGame:
	extends RrfPictureSpellingGame

	func solving_can_be_cut() -> bool:
		return false

class SyntheticPlace:
	extends RrfPictureSpellingPlace

	func _init() -> void:
		super()
		speakers[TALKER] = {FIELD_KIND: KIND_CHARACTER, FIELD_SHEET: RrfAssets.PICTURE_SPELLING_SINGER_SHEET, FIELD_LAYER: 6}
		loop_sounds = ["14442"]
		has_farewell = true
		exit_works_when_locked = false
		game_class = SyntheticGame

	func table(screen: RrfScreen) -> Dictionary:
		var copy: Dictionary = screen.words().table(table_name).duplicate(true)
		copy["farewell"] = [copy.hints[RABBIT][0]]
		return copy

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: RrfModule

	func _module() -> TlcShellModule:
		return module

	func screen() -> RrfOutsideScreen:
		return module.flow.base_screen() as RrfOutsideScreen

	func game() -> RrfPictureSpellingGame:
		return screen().game

	func table() -> Dictionary:
		return module.words().table(RrfAssets.TABLE_PICTURE_SPELLING)

	func arrive() -> void:
		module.replace_screen("hub")
		step(CHANGE_TICKS)
		module.replace_screen(SCREEN_NAME)
		step()

	func visit() -> void:
		module.session.clear_first_visit(SCREEN_NAME)
		arrive()

	func wait() -> void:
		visit()
		press(KEY_SPACE)

	func speak_step() -> void:
		finish_voices([screen().loop_handle])
		step()

	func settle() -> bool:
		for ii in TICK_LIMIT:
			if screen().state == RrfOutsideScreen.State.WAITING:
				return true
			speak_step()
		return false

	func playing_keys() -> Array:
		return host.sound_pool._voices.filter(func(voice): return voice != null).map(func(voice): return voice.key)

	func clip_keys() -> Array:
		return screen().talk.lines.map(func(line): return str(line.clip))

	func click_spot(spot_name: String) -> void:
		click(Vector2(screen().hotspots.spot_rect(spot_name).get_center()))

	func plate_of(is_right: bool) -> int:
		var rules = game().rules
		return range(3).filter(func(plate): return rules.is_right(plate) == is_right and not rules.is_used(plate))[0]

	func answer(is_right: bool) -> int:
		var plate = plate_of(is_right)
		click_spot(PLATES[plate])
		return plate

	func ctrl_p() -> void:
		var chord = EngineTestSupport.key_press(KEY_P)
		chord.ctrl_pressed = true
		module.flow.handle_input(chord)
		step(CHANGE_TICKS)

	func go_to(screen_name: String) -> bool:
		for ii in TICK_LIMIT:
			if module.current_screen == screen_name:
				return true
			step()
		return false

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	for test_name in [
		"_test_door", "_test_first_visit", "_test_locked_exit", "_test_greetings", "_test_board_picture", "_test_wrong", "_test_cut_answer",
		"_test_right", "_test_solving", "_test_skip", "_test_leaving_late", "_test_regions", "_test_hints", "_test_board", "_test_back", "_test_synthetic",
	]:
		var harness = _open(runner)
		call(test_name, runner, harness)
		harness.stop()

func _open(runner: Node) -> Harness:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var harness = Harness.new()
	harness.attach(runner, "rrf", ShellTestSupport.SharedPacks.open_path(PACK_PATH), SAVE_DIRECTORY, RrfAssets.NATIVE_SIZE)
	harness.module = RrfModule.new()
	harness.start_module()
	harness.module.random_pick.random.seed = SEED
	harness.module.session.create_profile(PLAYER_NAME)
	harness.module.session.sign_in(PLAYER_NAME)
	return harness

func _reloaded(harness: Harness) -> RrfSession:
	var session = RrfSession.load_from(SAVE_DIRECTORY, harness.module.session.clock_table)
	session.sign_in(PLAYER_NAME)
	return session

func _test_door(runner: Node, harness: Harness) -> void:
	harness.module.session.clear_first_visit("hub")
	harness.module.replace_screen("hub")
	harness.step(CHANGE_TICKS)
	harness.press(KEY_SPACE)
	harness.click(Vector2(harness.module.flow.base_screen().hotspots.spot_rect("treehouse").get_center()))
	for ii in TICK_LIMIT:
		if harness.module.current_screen == SCREEN_NAME:
			break
		if harness.module.current_screen == "travel":
			harness.host.movie_player.player.finished.emit()
		harness.finish_voices()
		harness.step()
	harness.step()
	runner.assert_true(harness.screen() != null and harness.screen().state == GREETING, "the treehouse door leads to the outside screen")
	runner.assert_true(harness.playing_keys() == [harness.clip_keys()[0]], "only the greeting's voice plays " + str(harness.playing_keys()))

func _test_first_visit(runner: Node, harness: Harness) -> void:
	harness.arrive()
	var screen = harness.screen()
	var expected: Array = harness.table().first_visit.map(func(line): return str(line.clip))
	runner.assert_true(screen.is_first_greeting and harness.clip_keys() == expected and expected.size() == 5, "five lines in table order")
	for plate in PLATES:
		harness.click_spot(plate)
	harness.press(KEY_SPACE)
	harness.ctrl_p()
	runner.assert_true(screen.state == GREETING and harness.module.flow.overlays().is_empty() and range(3).all(func(plate): return not harness.game().rules.is_used(plate)), "the first greeting is locked")
	for ii in TICK_LIMIT:
		if screen.state != GREETING:
			break
		harness.speak_step()
	runner.assert_true(screen.state == TALKING and harness.clip_keys() == ["14441"], "the song starts by itself")
	runner.assert_true(not _reloaded(harness).is_first_visit(SCREEN_NAME), "the cleared flag is saved")
	var plate = harness.answer(false)
	runner.assert_true(screen.state == ANSWERING and harness.game().rules.is_used(plate), "a letter cuts the song and answers")

func _test_locked_exit(runner: Node, harness: Harness) -> void:
	harness.arrive()
	harness.click_spot("exit")
	runner.assert_true(harness.go_to("travel") and harness.module.trip.destination == "hub", "the exit leaves the first greeting")
	runner.assert_true(harness.module.session.is_first_visit(SCREEN_NAME), "the flag stays set")

func _test_greetings(runner: Node, harness: Harness) -> void:
	var said: Array = []
	for ii in 3:
		harness.visit()
		said.append(harness.table().greetings.find(harness.screen().talk.lines))
	runner.assert_true(not said.has(-1) and said[0] != said[1] and said[2] == said[0], "the two greetings alternate " + str(said))
	var plate = harness.answer(false)
	runner.assert_true(harness.screen().state == ANSWERING and harness.game().rules.is_used(plate), "a press cuts the greeting and acts")

func _test_board_picture(runner: Node, harness: Harness) -> void:
	harness.wait()
	var game = harness.game()
	var board = game.board
	runner.assert_true(board.word_picture.drawn_cels.size() == 1 and board.word_text == game.rules.question_text() and board.word_text.contains("_"), "the word stands with its gap")
	runner.assert_true(board.word_ink == 253 and board.letter_actors.all(func(actor): return actor != null) and game.rules.letters().size() == 3, "ink and three letters")
	var box = board.word_box()
	runner.assert_true(box.position.y == 174 and box.size.y == 23 and box.position.x == 320 - box.size.x / 2, "the word box is centered " + str(box))
	runner.assert_true(range(3).all(func(plate): return board.plate_rect(plate) == harness.screen().hotspots.spot_rect(PLATES[plate])), "the letter regions are the plates")

func _test_wrong(runner: Node, harness: Harness) -> void:
	harness.wait()
	var game = harness.game()
	var plate = harness.answer(false)
	runner.assert_true(harness.playing_keys().has("14526") and game.board.letter_actors[plate] == null, "the press sounds and the letter leaves")
	runner.assert_true(game.board.word_text == game.rules.text_with(plate) and game.board.word_ink == 148, "the chosen letter shows")
	runner.assert_true(harness.clip_keys() == game.rules.answer_clips(plate) and harness.clip_keys().size() == 5, "five clips")
	harness.step(CHANGE_TICKS)
	runner.assert_true(game.board.plate_frames[plate] == 2, "the plate keeps frame 2")
	runner.assert_true(harness.settle(), "the speech ends")
	runner.assert_true(game.board.word_text == game.rules.question_text() and game.board.word_ink == 253 and game.board.plate_frames[plate] == 2, "the question stands again")
	harness.host.sound_pool.stop_all()
	harness.click_spot(PLATES[plate])
	runner.assert_true(harness.playing_keys() == ["14525"] and harness.screen().state == WAITING, "a used letter only sounds")
	runner.assert_true(harness.screen().cursor_at(harness.screen().hotspots.spot_rect(PLATES[plate]).get_center()) == 2, "a used letter shows the arrow")

func _test_cut_answer(runner: Node, harness: Harness) -> void:
	harness.wait()
	var first = harness.answer(false)
	var second = harness.answer(false)
	var game = harness.game()
	runner.assert_true(first != second and game.board.word_text == game.rules.text_with(second) and harness.clip_keys() == game.rules.answer_clips(second), "the new letter answers")

func _test_right(runner: Node, harness: Harness) -> void:
	harness.wait()
	var game = harness.game()
	var plate = harness.answer(true)
	runner.assert_true(game.board.word_text == game.rules.word() and game.board.word_ink == 28, "the whole word in the right ink")
	runner.assert_true(harness.module.session.solved("treehouse") == 1 and _reloaded(harness).solved("treehouse") == 1, "the solve counts at once and is saved")
	runner.assert_true(harness.clip_keys() == game.rules.answer_clips(plate) and harness.clip_keys().size() == 4, "four clips")

func _phase(screen: RrfOutsideScreen) -> String:
	if not screen.game.board.plates.is_empty():
		return "effect"
	var items: Array = screen.talk.queue._items
	if items.is_empty():
		return "hidden"
	return "way_in" if items[0] is RrfQueueAnimation else "rabbit"

func _test_solving(runner: Node, harness: Harness) -> void:
	harness.wait()
	harness.answer(true)
	var screen = harness.screen()
	for ii in TICK_LIMIT:
		if screen.state == SOLVING:
			break
		harness.speak_step()
	var counts = {}
	var way_in = harness.game().way_in
	var last_way_in: Array = []
	for ii in TICK_LIMIT:
		if harness.module.current_screen != SCREEN_NAME:
			break
		var phase = _phase(screen)
		counts[phase] = counts.get(phase, 0) + 1
		if phase == "rabbit":
			last_way_in = way_in.drawn_cels.duplicate()
		harness.speak_step()
	runner.assert_true(counts == {"effect": 7, "way_in": 6, "rabbit": 16, "hidden": 1}, "solving timing " + str(counts))
	runner.assert_true(last_way_in.size() == 1, "the way in keeps its last frame")
	runner.assert_true(harness.module.current_screen == "treehouse" and harness.module.flow.base_screen() is RrfInsideScreen, "the treehouse follows without a movie")

func _test_skip(runner: Node, harness: Harness) -> void:
	harness.wait()
	harness.answer(true)
	harness.press(KEY_SPACE)
	harness.step(CHANGE_TICKS)
	var inside = harness.module.flow.base_screen() as RrfInsideScreen
	runner.assert_true(inside != null and inside.state == RrfInsideScreen.State.GREETING, "one press reaches the treehouse and its greeting goes on")

func _test_leaving_late(runner: Node, harness: Harness) -> void:
	harness.wait()
	harness.answer(true)
	harness.click_spot("exit")
	runner.assert_true(harness.go_to("travel") and harness.module.session.solved("treehouse") == 1, "the exit during the praise keeps the count")
	harness.wait()
	harness.answer(true)
	for ii in TICK_LIMIT:
		if harness.screen().state == SOLVING:
			break
		harness.speak_step()
	harness.click(Vector2(Vector2i(320, 450)))
	runner.assert_true(harness.go_to("treehouse"), "the exit region while solving goes inside")

func _test_regions(runner: Node, harness: Harness) -> void:
	harness.visit()
	var screen = harness.screen()
	runner.assert_true(screen.cursor_at(Vector2i(60, 300)) == 2 and screen.cursor_at(Vector2i(320, 450)) == 2, "the arrow shows while anyone speaks")
	harness.press(KEY_SPACE)
	for expected in [[Vector2i(300, 100), "word_picture", 2], [Vector2i(550, 60), "singer", 3], [Vector2i(320, 260), "letter_1", 3], [Vector2i(320, 300), "letter_2", 3], [Vector2i(320, 350), "letter_3", 3], [Vector2i(60, 300), "rabbit", 3], [Vector2i(540, 320), "talker", 3], [Vector2i(320, 450), "exit", 8], [Vector2i(60, 450), "rabbit", 3], [EMPTY_POINT, "background", 2]]:
		runner.assert_true(screen.hotspots.spot_at(Vector2(expected[0])) == expected[1] and screen.cursor_at(expected[0]) == expected[2], str(expected[0]) + " is " + expected[1])
	harness.click_spot("word_picture")
	runner.assert_true(harness.clip_keys() == [harness.game().rules.word_clip()], "the picture says the word")
	harness.press(KEY_SPACE)
	harness.click_spot("singer")
	runner.assert_true(harness.clip_keys() == ["14441"], "the singer sings")

func _test_hints(runner: Node, harness: Harness) -> void:
	harness.wait()
	var greeting: Array = harness.screen().talk.question
	var said: Array = []
	for ii in 2:
		harness.click_spot("rabbit")
		said.append(harness.clip_keys()[0])
		harness.settle()
	said.sort()
	runner.assert_true(said == ["10089", "10090"], "the rabbit gives both lines " + str(said))
	harness.click_spot("talker")
	runner.assert_true(harness.screen().talk.lines == greeting, "the talker repeats the greeting")
	harness.settle()
	harness.screen().restart_idle()
	harness.screen().talk.lines = []
	harness.step(IDLE_TICKS - 2)
	var motion = InputEventMouseMotion.new()
	motion.position = Vector2(EMPTY_POINT)
	harness.module.flow.handle_input(motion)
	runner.assert_true(harness.screen().state == WAITING, "not idle yet")
	harness.step(2)
	runner.assert_true(harness.screen().state == TALKING and harness.screen().talk.lines == greeting, "idle repeats the question")

func _test_board(runner: Node, harness: Harness) -> void:
	harness.arrive()
	harness.ctrl_p()
	runner.assert_true(harness.module.flow.overlays().is_empty(), "no board in the first greeting")
	for hint in [false, true]:
		harness.wait()
		if hint:
			harness.click_spot("rabbit")
		harness.ctrl_p()
		runner.assert_true(harness.screen().state == OVERLAY and harness.module.flow.top_screen() is RrfOptionsBoard and not harness.screen().talk.is_speaking(), "the board opens")
		harness.module.close_overlay_and_resume()
		harness.step()
		runner.assert_true(harness.screen().state == WAITING, "return stays")
	harness.ctrl_p()
	harness.module.close_overlay(func(): harness.module.follow_back(SCREEN_NAME))
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.go_to("travel") and harness.module.trip.destination == "hub", "the screen's exit goes to the hub")

func _test_back(runner: Node, harness: Harness) -> void:
	harness.arrive()
	harness.press(KEY_ESCAPE)
	runner.assert_true(harness.go_to("travel"), "escape leaves the first greeting")
	harness.wait()
	harness.module.handle_back()
	runner.assert_true(harness.go_to("travel"), "back leaves while waiting")
	harness.wait()
	harness.answer(true)
	for ii in TICK_LIMIT:
		if harness.screen().state == SOLVING:
			break
		harness.speak_step()
	harness.press(KEY_ESCAPE)
	runner.assert_true(harness.go_to("treehouse"), "escape while solving goes inside")
	harness.module.session.delete_profile(PLAYER_NAME)
	harness.module.session.create_profile(PLAYER_NAME)
	harness.module.session.sign_in(PLAYER_NAME)
	harness.arrive()
	var remaining: int = harness.screen().talk.queue._items.size()
	harness.module.ask_to_leave()
	harness.step(CHANGE_TICKS)
	harness.press(KEY_N)
	harness.step_until(func():
		harness.finish_voices()
		return harness.module.flow.overlays().is_empty(), TICK_LIMIT)
	runner.assert_true(harness.screen().state == GREETING and harness.screen().talk.queue._items.size() < remaining, "no goes on with the next clip")

func _test_synthetic(runner: Node, harness: Harness) -> void:
	var screen = RrfOutsideScreen.new()
	screen.module = harness.module
	screen.place_config = SyntheticPlace.new()
	harness.module.current_screen = SCREEN_NAME
	harness.module.flow.goto(screen)
	harness.step()
	runner.assert_true(screen.talk.characters.size() == 3 and harness.playing_keys().has("14442"), "the second place stands with its loop")
	harness.click_spot("exit")
	runner.assert_true(screen.state == GREETING, "its exit is locked in the first greeting")
	for ii in TICK_LIMIT:
		if screen.state != GREETING:
			break
		harness.speak_step()
	harness.press(KEY_SPACE)
	harness.answer(true)
	for ii in TICK_LIMIT:
		if screen.state == SOLVING:
			break
		harness.speak_step()
	harness.press(KEY_SPACE)
	harness.press(KEY_ESCAPE)
	harness.click_spot("exit")
	runner.assert_true(screen.state == SOLVING, "its ending cannot be cut")
	screen.state = WAITING
	screen.talk.queue.clear()
	harness.click_spot("exit")
	runner.assert_true(screen.state == FAREWELL and harness.clip_keys().size() == 1, "it says farewell")
	for ii in TICK_LIMIT:
		if harness.module.current_screen != SCREEN_NAME:
			break
		harness.speak_step()
	runner.assert_true(harness.module.current_screen == "travel", "then it leaves")
