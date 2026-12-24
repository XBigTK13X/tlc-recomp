extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")

const SAVE_DIRECTORY = "user://test_rrf_animal_map/"
const PACK_PATH = "res://retail/rrf.tlczip"
const SEED = 11
const PLAYER_NAME = "Amy"
const SCREEN_NAME = "animal_map"
const PLACE_NAME = "workshop"
const TICK_LIMIT = 800
const IDLE_TICKS = 500
const CHANGE_TICKS = 2
const EMPTY_POINT = Vector2i(250, 20)
const EXIT_POINT = Vector2i(610, 180)
const GREETING = RrfOutsideScreen.State.GREETING
const WAITING = RrfOutsideScreen.State.WAITING
const ANSWERING = RrfOutsideScreen.State.ANSWERING
const TALKING = RrfOutsideScreen.State.TALKING
const SOLVING = RrfOutsideScreen.State.SOLVING
const FAREWELL = RrfOutsideScreen.State.FAREWELL
const OVERLAY = RrfOutsideScreen.State.OVERLAY

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: RrfModule

	func _module() -> TlcShellModule:
		return module

	func screen() -> RrfOutsideScreen:
		return module.flow.base_screen() as RrfOutsideScreen

	func game() -> RrfAnimalMapGame:
		return screen().game

	func table() -> Dictionary:
		return module.words().table(RrfAssets.TABLE_ANIMAL_MAP)

	func arrive() -> void:
		module.replace_screen("hub")
		step(CHANGE_TICKS)
		module.replace_screen(SCREEN_NAME)
		step()

	func wait() -> void:
		module.session.clear_first_visit(SCREEN_NAME)
		arrive()
		press(KEY_SPACE)

	func speak_step() -> void:
		finish_voices([screen().loop_handle])
		step()

	func speak_until(state: int) -> bool:
		for ii in TICK_LIMIT:
			if screen().state == state:
				return true
			speak_step()
		return false

	func playing_keys() -> Array:
		return host.sound_pool._voices.filter(func(voice): return voice != null).map(func(voice): return voice.key)

	func clip_keys() -> Array:
		return screen().talk.lines.map(func(line): return str(line.clip))

	func point_of(animal: int, from_foot: bool = false) -> Vector2i:
		var box = game().board.boxes[animal]
		for row in box.size.y:
			var yy = box.end.y - 1 - row if from_foot else box.position.y + row
			for xx in range(box.position.x, box.end.x):
				var point = Vector2i(xx, yy)
				if game().board.animal_at(point) == animal and screen().hotspots.spot_at(Vector2(point)) == "background":
					return point
		return Vector2i(-1, -1)

	func empty_point_in(animal: int) -> Vector2i:
		var box = game().board.boxes[animal]
		for yy in range(box.position.y, box.end.y):
			for xx in range(box.position.x, box.end.x):
				var point = Vector2i(xx, yy)
				if game().board.animal_at(point) == RrfAnimalMapBoard.NO_ANIMAL and screen().hotspots.spot_at(Vector2(point)) == "background":
					return point
		return Vector2i(-1, -1)

	func click_animal(animal: int) -> void:
		click(Vector2(point_of(animal)))

	func click_spot(spot_name: String) -> void:
		click(Vector2(screen().hotspots.spot_rect(spot_name).get_center()))

	func ctrl_p() -> void:
		var chord = EngineTestSupport.key_press(KEY_P)
		chord.ctrl_pressed = true
		module.flow.handle_input(chord)
		step(CHANGE_TICKS)

	func go_to(screen_name: String) -> bool:
		for ii in TICK_LIMIT:
			if module.current_screen == screen_name:
				return true
			speak_step() if screen() != null else step()
		return false

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	for test_name in [
		"_test_door", "_test_first_visit", "_test_greetings", "_test_board_picture", "_test_hits", "_test_wrong", "_test_right",
		"_test_cuts", "_test_ending", "_test_regions", "_test_hints", "_test_exit", "_test_board",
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
	harness.click(Vector2(harness.module.flow.base_screen().hotspots.spot_rect(PLACE_NAME).get_center()))
	for ii in TICK_LIMIT:
		if harness.module.current_screen == SCREEN_NAME:
			break
		if harness.module.current_screen == "travel":
			harness.host.movie_player.player.finished.emit()
		harness.finish_voices()
		harness.step()
	harness.step()
	runner.assert_true(harness.screen() != null and harness.screen().state == GREETING, "the workshop door leads to the outside screen")
	var music: Dictionary = harness.table().music
	var heard: Array = []
	for ii in 6:
		harness.arrive()
		var screen = harness.screen()
		runner.assert_true(harness.playing_keys().has(screen.loop_sound) and music.choices.has(screen.loop_sound), "the music loops " + screen.loop_sound)
		heard.append(screen.loop_sound)
	runner.assert_true(range(heard.size() - 1).all(func(index): return heard[index] == music.usual or heard[index + 1] == music.usual), "every second visit has the usual music " + str(heard))

func _test_first_visit(runner: Node, harness: Harness) -> void:
	harness.arrive()
	var screen = harness.screen()
	var expected: Array = harness.table().first_visit.map(func(line): return str(line.clip))
	runner.assert_true(screen.is_first_greeting and harness.clip_keys() == expected and expected.size() == 6, "the walk in and five lines")
	harness.click_animal(0)
	harness.click_spot("exit")
	harness.press(KEY_SPACE)
	harness.ctrl_p()
	runner.assert_true(screen.state == GREETING and harness.module.flow.overlays().is_empty() and harness.module.current_screen == SCREEN_NAME, "the first greeting is locked")
	runner.assert_true(harness.speak_until(TALKING) and harness.clip_keys() == ["14440"], "the song starts by itself")
	runner.assert_true(not _reloaded(harness).is_first_visit(SCREEN_NAME), "the cleared flag is saved")
	harness.click_animal(1)
	runner.assert_true(screen.state == ANSWERING, "an animal press cuts the song and answers")

func _test_greetings(runner: Node, harness: Harness) -> void:
	harness.module.session.clear_first_visit(SCREEN_NAME)
	var said: Array = []
	for ii in 3:
		harness.arrive()
		said.append(harness.table().greetings.find(harness.screen().talk.lines))
	runner.assert_true(not said.has(-1) and said[0] != said[1] and said[2] == said[0], "the two greetings alternate " + str(said))
	harness.click_animal(1)
	var rabbit: RrfCharacter = harness.screen().talk.characters.rabbit
	runner.assert_true(harness.screen().state == ANSWERING and rabbit.pose == 0, "one press cuts and answers, the rabbit at rest")

func _test_board_picture(runner: Node, harness: Harness) -> void:
	for solved in [0, 2]:
		for ii in solved:
			harness.module.session.count_solved(PLACE_NAME)
		harness.wait()
		var screen = harness.screen()
		var rules = harness.game().rules
		var board = harness.game().board
		var expected = RrfAnimalMapRules.set_for(rules.habitat(), solved, 2, int(harness.table().single_set_habitat))
		runner.assert_true(rules.set_number() == expected and board.painting.sheet.key == RrfAssets.ANIMAL_MAP_PAINTING_SHEETS[rules.habitat()] and board.painting.drawn_cels.size() == 1, "the painting of the habitat")
		runner.assert_true(board.animals.size() in [4, 5], "four or five animals")
		for animal in board.animals.size():
			var actor = board.animals[animal]
			runner.assert_true(actor.sheet.key == RrfAssets.ANIMAL_MAP_SET_SHEETS[rules.set_number()] and actor.drawn_cels.size() == 1 and actor.layer == screen.layer_base + 4 + 2 * board.ranks[animal], "animal " + str(animal) + " stands on its rank")
		var babs: RrfCharacter = screen.talk.characters.babs
		var hidden = RrfCharacterSheet.HIDDEN_FRAME
		runner.assert_true(babs.pose == 0 and babs.shown_frames[3] == 5 and babs.shown_frames[5] == hidden and babs.shown_frames[6] == hidden, "Babs rests with one left arm " + str(babs.shown_frames))
		runner.assert_true(babs.shown_frames.filter(func(frame): return frame != hidden).size() == 4, "body, talker, and two arms " + str(babs.shown_frames))
		harness.click_spot("babs")
		harness.speak_until(WAITING)
		runner.assert_true(babs.shown_frames[3] == 5 and babs.shown_frames[5] == hidden and babs.shown_frames[6] == hidden, "also after a line")
		runner.assert_true(screen.talk.characters.singer.shown_frames[0] == 2, "the birds hold their first part")

func _test_hits(runner: Node, harness: Harness) -> void:
	harness.wait()
	var screen = harness.screen()
	var count = harness.game().board.animals.size()
	for animal in range(count - 1, -1, -1):
		var point = harness.point_of(animal)
		var foot = harness.point_of(animal, true)
		var empty = harness.empty_point_in(animal)
		runner.assert_true(screen.cursor_at(point) == RrfAssets.CursorNumber.POINTING and screen.cursor_at(foot) == RrfAssets.CursorNumber.POINTING, "animal " + str(animal) + " points, pole too")
		runner.assert_true(empty.x >= 0 and screen.cursor_at(empty) == RrfAssets.CursorNumber.ARROW, "an empty pixel of its box does not")
		harness.click(Vector2(empty))
		runner.assert_true(screen.state == WAITING, "and does nothing")
		harness.click(Vector2(foot))
		runner.assert_true(screen.state == ANSWERING, "the pole answers")
		if animal != 0:
			harness.speak_until(WAITING)

func _test_wrong(runner: Node, harness: Harness) -> void:
	harness.wait()
	var screen = harness.screen()
	var rules = harness.game().rules
	var table = harness.table()
	harness.host.sound_pool.stop_all()
	harness.click_animal(1)
	runner.assert_true(harness.playing_keys() == [str(table.wrong_sound)], "the wrong sound comes first " + str(harness.playing_keys()))
	var keys = harness.clip_keys()
	runner.assert_true(keys.size() == 3 and keys[1] in table.wrong and keys[2] == str(table.habitat_clips[rules.habitat()]), "two lines, the last for the habitat " + str(keys))
	harness.speak_until(WAITING)
	runner.assert_true(harness.game().board.animals[1].drawn_cels.size() == 1 and harness.module.session.solved(PLACE_NAME) == 0, "nothing changes")
	harness.click_animal(1)
	runner.assert_true(screen.state == ANSWERING, "it can be pressed again")

func _test_right(runner: Node, harness: Harness) -> void:
	harness.wait()
	var rules = harness.game().rules
	var table = harness.table()
	harness.host.sound_pool.stop_all()
	harness.click_animal(0)
	runner.assert_true(harness.module.session.solved(PLACE_NAME) == 1 and _reloaded(harness).solved(PLACE_NAME) == 1, "the solve counts as the speech starts")
	runner.assert_true(harness.playing_keys().has(str(table.right_sound)), "the right sound")
	var keys = harness.clip_keys()
	runner.assert_true(keys.size() == 3 and keys[1] in table.right and keys[2] == str(table.set_clips[rules.set_number()]), "two lines, the last for the set " + str(keys))
	runner.assert_true(harness.speak_until(SOLVING), "then the ending")

func _test_cuts(runner: Node, harness: Harness) -> void:
	for input_name in ["press", "key", "exit", "back", "board"]:
		harness.wait()
		var screen = harness.screen()
		harness.click_animal(0)
		match input_name:
			"press":
				harness.click(Vector2(EMPTY_POINT))
			"key":
				harness.press(KEY_SPACE)
			"exit":
				harness.click(Vector2(EXIT_POINT))
			"back":
				harness.module.handle_back()
			"board":
				harness.ctrl_p()
		runner.assert_true(screen.state == SOLVING and harness.game().crook != null, input_name + " starts the ending")
		runner.assert_true(harness.module.flow.overlays().is_empty() and harness.module.current_screen == SCREEN_NAME, input_name + " goes nowhere else")

func _test_ending(runner: Node, harness: Harness) -> void:
	harness.wait()
	var table = harness.table()
	harness.click_animal(0)
	var screen = harness.screen()
	harness.host.sound_pool.stop_all()
	harness.press(KEY_SPACE)
	var crook = harness.game().crook
	var board = harness.game().board
	var rabbit: RrfCharacter = screen.talk.characters.rabbit
	runner.assert_true(harness.playing_keys().has(str(table.crook_sounds[0])) and crook.step_index == 0, "the crook starts with its sound")
	runner.assert_true(crook.crook.drawn_cels.size() == 1 and crook.crook.base_position.x < 0 and crook.tip.drawn_cels.is_empty(), "it is drawn although it sticks out")
	runner.assert_true(crook.crook.layer < board.animals[0].layer and crook.tip.layer > board.animals[0].layer, "behind and in front of its animal")
	var pushed = false
	var ticks = 0
	while ticks < TICK_LIMIT and crook.step_index < crook.steps.size() - 1:
		harness.press(KEY_SPACE)
		harness.click(Vector2(EXIT_POINT))
		harness.module.handle_back()
		harness.step()
		ticks += 1
		pushed = pushed or harness.playing_keys().has(str(table.crook_sounds[1]))
	runner.assert_true(ticks == crook.steps.size() - 1 and pushed, "one step per tick with the push " + str(ticks))
	runner.assert_true(screen.state == SOLVING and harness.module.current_screen == SCREEN_NAME, "nothing changes it")
	runner.assert_true(crook.tip.drawn_cels.size() == 1 and board.boxes[0].end.x + crook.steps[-1].animal_shift < 0 and board.animals[0].base_position.x == crook.steps[-1].animal_shift, "the animal is gone")
	harness.step(2)
	runner.assert_true(screen.talk.queue.is_busy() and rabbit.pose != RrfCharacter.NO_POSE, "one more line, the rabbit stays")
	runner.assert_true(harness.go_to(PLACE_NAME) and harness.module.flow.base_screen() is RrfInsideScreen, "the workshop follows")

func _test_regions(runner: Node, harness: Harness) -> void:
	harness.wait()
	var screen = harness.screen()
	for expected in [[Vector2i(480, 60), "birds", 3], [Vector2i(560, 300), "rabbit", 3], [Vector2i(30, 300), "babs", 3], [EXIT_POINT, "exit", 6], [EMPTY_POINT, "background", 2]]:
		runner.assert_true(screen.hotspots.spot_at(Vector2(expected[0])) == expected[1] and screen.cursor_at(expected[0]) == expected[2], str(expected[0]) + " is " + expected[1])
	for expected in [["babs", "12930"], ["rabbit", "12921"], ["birds", "14440"]]:
		harness.click_spot(expected[0])
		runner.assert_true(harness.clip_keys() == [expected[1]], expected[0] + " says its line")

func _test_hints(runner: Node, harness: Harness) -> void:
	harness.wait()
	var screen = harness.screen()
	var said: Array = []
	for ii in 3:
		screen.restart_idle()
		screen.talk.lines = []
		harness.step(IDLE_TICKS - 2)
		runner.assert_true(screen.state == WAITING, "not idle yet")
		harness.step(2)
		runner.assert_true(screen.state == TALKING, "idle speaks")
		said.append(harness.clip_keys())
		harness.speak_until(WAITING)
	runner.assert_true(said[0] != said[1] and said[2] == said[0] and said.all(func(keys): return keys in [["12930"], ["12921"]]), "the two hints alternate " + str(said))

func _test_exit(runner: Node, harness: Harness) -> void:
	harness.wait()
	var habitat = harness.game().rules.habitat()
	harness.click(Vector2(EXIT_POINT))
	var screen = harness.screen()
	var farewells: Array = harness.table().farewell
	runner.assert_true(screen.state == FAREWELL and screen.talk.lines in farewells and farewells.size() == 6, "a farewell and the walk off")
	var rabbit: RrfCharacter = screen.talk.characters.rabbit
	for ii in TICK_LIMIT:
		if not screen.talk.is_speaking():
			break
		harness.speak_step()
	runner.assert_true(rabbit.pose == RrfCharacter.NO_POSE and harness.module.current_screen == SCREEN_NAME, "he is hidden before the change")
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.current_screen == "travel" and harness.module.trip.destination == "hub", "then the hub with its movie")
	harness.wait()
	runner.assert_true(harness.game().rules.habitat() != habitat and harness.module.session.solved(PLACE_NAME) == 0, "nothing of the round is kept")
	harness.click(Vector2(EXIT_POINT))
	harness.press(KEY_SPACE)
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.current_screen == "travel", "a press cuts the walk")

func _test_board(runner: Node, harness: Harness) -> void:
	harness.wait()
	var music = harness.screen().loop_sound
	harness.ctrl_p()
	runner.assert_true(harness.screen().state == OVERLAY and harness.module.flow.top_screen() is RrfOptionsBoard and not harness.playing_keys().has(music), "the board opens and the music stops")
	harness.module.close_overlay_and_resume()
	harness.step()
	runner.assert_true(harness.screen().state == WAITING and harness.playing_keys().has(music), "the same music starts again")
