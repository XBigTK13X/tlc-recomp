extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const State = RrfAnimalRiddlesScreen.State

const SAVE_DIRECTORY = "user://test_rrf_animal_riddles/"
const PACK_PATH = "res://retail/rrf.tlczip"
const PLAYER_NAME = "Amy"
const SCREEN_NAME = "animal_riddles"
const SEED = 47
const TICK_LIMIT = 900
const CHANGE_TICKS = 3

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: RrfModule

	func _module() -> TlcShellModule:
		return module

	func screen() -> RrfAnimalRiddlesScreen:
		return module.flow.base_screen() as RrfAnimalRiddlesScreen

	func state() -> RrfAnimalRiddlesScreen.State:
		return screen().state

	func board() -> RrfAnimalRiddlesBoard:
		return screen().board

	func machine() -> RrfAnimalRiddlesMachine:
		return screen().machine

	func talk() -> RrfAnimalRiddlesTalk:
		return screen().talk

	func effects() -> Array[String]:
		return screen().effects

	func playing_keys() -> Array:
		return host.sound_pool._voices.filter(func(voice): return voice != null).map(func(voice): return voice.key)

	func speak_step() -> void:
		finish_voices([screen().loop_handle] if screen() != null else [])
		step()

	func speak_until(condition: Callable) -> bool:
		for ii in TICK_LIMIT:
			if condition.call():
				return true
			speak_step()
		return false

	func wait() -> bool:
		return speak_until(func(): return state() == State.WAITING and not talk().is_speaking())

	func arrive(is_cut: bool = true) -> void:
		module.replace_screen(SCREEN_NAME)
		step(CHANGE_TICKS)
		if is_cut and state() == State.GREETING and not screen().is_first_greeting:
			key(KEY_SPACE)

	func key(keycode: Key) -> void:
		module.flow.handle_input(EngineTestSupport.key_press(keycode))

	func point_of(spot: String) -> Vector2:
		return Vector2(screen().hotspots.spot_rect(spot).get_center())

	func click_spot(spot: String) -> void:
		click(point_of(spot))

	func button(column: int) -> void:
		click_spot("button_" + str(column))

	func park(place: int, line: int, center: int) -> RrfAnimalRiddlesAnimal:
		var parked = machine().animals()[place]
		parked.line = line
		parked.position = Vector2i(center - parked.width / 2, 100 + 72 * line)
		parked.throw_step = -1
		parked.claw_step = -1
		return parked

	func clear_lines() -> void:
		for animal in machine().animals():
			animal.hide()

	func throw_to_log(place: int, fits: bool, column: int) -> void:
		var parked = park(place, 0, RrfAnimalRiddlesMachine.FLAP_LEFT + RrfAnimalRiddlesMachine.COLUMN_STEP * column + 18)
		parked.fits = fits
		speak_until(func(): return not board().is_button_down())
		step(RrfAnimalRiddlesMachine.LOCK_TICKS)
		parked.position.x = RrfAnimalRiddlesMachine.FLAP_LEFT + RrfAnimalRiddlesMachine.COLUMN_STEP * column + 18 - parked.width / 2
		button(column)
		speak_until(func(): return parked.throw_step < 0)

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	for test_name in [
		"_test_layout", "_test_telling", "_test_waiting", "_test_press", "_test_flaps", "_test_right",
		"_test_wrong", "_test_solved", "_test_cursors", "_test_exits", "_test_levels", "_test_keys",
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
	harness.module.session.clear_first_visit(SCREEN_NAME)
	harness.module.session.mark_hour_shown(12)
	harness.arrive()
	return harness

func _test_layout(runner: Node, harness: Harness) -> void:
	var screen = harness.screen()
	var board = harness.board()
	var base = screen.layer_base
	runner.assert_true(screen.stage.palette_key == RrfAssets.ANIMAL_RIDDLES_PALETTE and screen.stage.background_key == RrfAssets.ANIMAL_RIDDLES_BACKGROUND, "palette and picture")
	runner.assert_true([board.line_actors.size(), board.flap_actors.size(), board.tunnel_actors.size(), board.tunnel_front_actors.size(), board.button_actors.size()] == [15, 12, 6, 3, 4], "parts of the machine")
	runner.assert_true(board.line_actors[7].base_position == Vector2i(174, 72) and board.line_actors[7].layer == base + 22, "line piece place and layer")
	runner.assert_true(board.flap_actors[9].base_position == Vector2i(24, 144) and board.flap_actors[9].layer == base + 29, "flap place and layer")
	runner.assert_true(board.log_actor.layer == base + 1 and board.tunnel_actors[2].layer == base + 42 and board.button_actors[0].layer == base + 46, "log, tunnel and button layers")
	runner.assert_true(board.animal_actors.all(func(actor): return actor.drawn_cels.is_empty()), "no animal")
	runner.assert_true((board.claw_back_actors + board.claw_front_actors).all(func(actor): return actor.drawn_cels.is_empty()), "no claw")
	runner.assert_true(harness.talk().babs.pose == 0 and board.boxes.size() == 37, "Babs at rest and a box for each animal")
	runner.assert_true(harness.playing_keys().has(RrfAssets.ANIMAL_RIDDLES_LOOP_SOUND), "the loop plays")

func _test_telling(runner: Node, harness: Harness) -> void:
	var board = harness.board()
	var rect = RrfAssets.ANIMAL_RIDDLES_TEXT_RECT
	var size = board.text_block.text_size()
	runner.assert_true(board.text_block.line_count() <= 2 and board.text_block.origin == rect.position + Vector2i(0, (rect.size.y - size.y) / 2), "the riddle is centered")
	var table: Dictionary = harness.screen().words().table(RrfAssets.TABLE_ANIMAL_RIDDLES)
	var rules = harness.screen().rules
	runner.assert_true(table.riddle_openers.has(harness.talk().requested[0]) and harness.talk().requested[1] == str(int(table.clue_base) + rules.clues()[0]), "opener and clue")
	harness.button(0)
	harness.click_spot("babs")
	harness.click_spot("background")
	runner.assert_true(harness.state() == State.TELLING and harness.effects().is_empty() and harness.talk().is_speaking(), "only the strip works while telling")
	harness.step(3)
	runner.assert_true(harness.machine().animals().all(func(animal): return not animal.is_shown()), "no animal enters while telling")
	harness.click_spot("exit")
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.current_screen == "workshop", "the strip leaves while telling")

func _test_waiting(runner: Node, harness: Harness) -> void:
	harness.wait()
	var machine = harness.machine()
	var board = harness.board()
	var launched: Array[int] = []
	var follows = true
	for tick in 150:
		harness.step()
		for place in machine.animals().size():
			var animal = machine.animals()[place]
			if not animal.is_shown():
				continue
			if not launched.has(place):
				launched.append(place)
				follows = follows and animal.position.x < 0
			var actor = board.animal_actors[place]
			follows = follows and actor.drawn_cels[0].position == animal.position and actor.layer == harness.screen().layer_base + 44
	runner.assert_true(follows and launched.slice(0, 3) == [1, 2, 3], "animals enter from the left in order " + str(launched))
	harness.clear_lines()
	var moving = harness.park(3, 2, 110)
	harness.button(0)
	runner.assert_true(moving.line == 1, "thrown to the middle line")
	harness.speak_until(func(): return moving.throw_step < 0)
	runner.assert_true(board.animal_layers[3] == 43, "layer 43 after landing on line 1")
	harness.step(RrfAnimalRiddlesMachine.LOCK_TICKS)
	moving.position.x = RrfAnimalRiddlesMachine.FLAP_LEFT - 42 + 10 - moving.width / 2
	harness.button(0)
	harness.speak_until(func(): return moving.throw_step < 0)
	runner.assert_true(moving.line == 0 and board.animal_layers[3] == 42, "layer 42 after landing on line 0")

func _test_press(runner: Node, harness: Harness) -> void:
	harness.wait()
	harness.clear_lines()
	var board = harness.board()
	harness.button(1)
	runner.assert_true(board.pressed_button == 1 and not board.pressed_actors[1].drawn_cels.is_empty() and board.button_actors[1].drawn_cels.is_empty(), "the pressed picture")
	runner.assert_true(harness.effects()[0] == RrfAssets.ANIMAL_RIDDLES_BUTTON_SOUND, "button sound")
	var count = harness.effects().size()
	harness.button(1)
	harness.button(2)
	runner.assert_true(harness.effects().size() == count, "no second press while a button is down")
	harness.step()
	runner.assert_true(not board.is_button_down() and not board.pressed_actors[1].drawn_cels.is_empty(), "other buttons work after one tick, the picture stays")
	harness.step()
	runner.assert_true(board.pressed_actors[1].drawn_cels.is_empty() and not board.button_actors[1].drawn_cels.is_empty(), "up after two ticks")

func _test_flaps(runner: Node, harness: Harness) -> void:
	harness.wait()
	harness.clear_lines()
	var board = harness.board()
	harness.button(1)
	runner.assert_true(harness.effects() == [RrfAssets.ANIMAL_RIDDLES_BUTTON_SOUND, RrfAssets.ANIMAL_RIDDLES_EMPTY_FLAP_SOUND], "empty flaps")
	var frames: Array[int] = [board.flap_frames[1]]
	for tick in 4:
		harness.step()
		harness.clear_lines()
		frames.append(board.flap_frames[1])
	runner.assert_true(frames == [0, 1, 2, 3, -1], "the flap opens once " + str(frames))
	harness.effects().clear()
	harness.button(1)
	runner.assert_true(harness.effects() == [RrfAssets.ANIMAL_RIDDLES_BUTTON_SOUND], "a locked column is silent")
	harness.step(RrfAnimalRiddlesMachine.LOCK_TICKS)
	harness.clear_lines()
	harness.park(0, 2, RrfAnimalRiddlesMachine.FLAP_LEFT - 84)
	harness.effects().clear()
	harness.button(0)
	runner.assert_true(harness.effects() == [RrfAssets.ANIMAL_RIDDLES_BUTTON_SOUND, RrfAssets.ANIMAL_RIDDLES_THROW_SOUND], "a throw")

func _test_right(runner: Node, harness: Harness) -> void:
	harness.wait()
	harness.clear_lines()
	var table: Dictionary = harness.screen().words().table(RrfAssets.TABLE_ANIMAL_RIDDLES)
	for order in 2:
		harness.talk().requested.clear()
		harness.throw_to_log(order, true, order)
		var animal = harness.machine().animals()[order]
		runner.assert_true(harness.effects().has(RrfAssets.ANIMAL_RIDDLES_RIGHT_SOUNDS[order]), "right sound " + str(order))
		runner.assert_true(harness.talk().requested == [table.found, str(int(table.animal_base) + animal.animal)], "two clips")
		runner.assert_true(harness.state() == State.WAITING and harness.board().animal_layers[order] == 41, "still waiting, on the log")
	harness.throw_to_log(2, true, 2)
	harness.step(RrfAnimalRiddlesMachine.LOCK_TICKS)
	var requested = harness.talk().requested.size()
	harness.effects().clear()
	harness.button(3)
	runner.assert_true(harness.effects().has(RrfAssets.ANIMAL_RIDDLES_BUTTON_SOUND) and harness.talk().requested.size() == requested, "buttons work and cut nothing")

func _test_wrong(runner: Node, harness: Harness) -> void:
	harness.wait()
	harness.clear_lines()
	var table: Dictionary = harness.screen().words().table(RrfAssets.TABLE_ANIMAL_RIDDLES)
	harness.talk().requested.clear()
	harness.throw_to_log(0, false, 1)
	var animal = harness.machine().animals()[0]
	var board = harness.board()
	runner.assert_true(harness.talk().requested == [table.gestures.lever] and board.animal_layers[0] == 38, "lever gesture and no line")
	var ticks = 0
	var claw_seen = false
	while animal.claw_step >= 0 and ticks < 40:
		harness.speak_step()
		claw_seen = claw_seen or not board.claw_front_actors[1].drawn_cels.is_empty()
		ticks += 1
	runner.assert_true(claw_seen and ticks <= 22 and not animal.is_shown(), "the claw takes it " + str(ticks))
	runner.assert_true(board.claw_back_actors[1].drawn_cels.is_empty(), "the claw is gone")
	runner.assert_true(harness.effects().has(RrfAssets.ANIMAL_RIDDLES_CLAW_DOWN_SOUND) and harness.effects().has(RrfAssets.ANIMAL_RIDDLES_CLAW_UP_SOUND), "claw sounds")
	runner.assert_true(harness.speak_until(func(): return animal.line == 2), "it rides again")

func _test_solved(runner: Node, harness: Harness) -> void:
	harness.wait()
	harness.clear_lines()
	var session = harness.module.session
	for column in 3:
		harness.throw_to_log(column, true, column)
	harness.wait()
	harness.throw_to_log(3, true, 3)
	runner.assert_true(harness.state() == State.WAITING and harness.talk().is_speaking() and session.rounds(SCREEN_NAME) == 0, "the last name is heard first")
	runner.assert_true(harness.speak_until(func(): return harness.state() == State.TELLING), "the next riddle")
	runner.assert_true(session.rounds(SCREEN_NAME) == 1, "one round counted")
	runner.assert_true(harness.machine().animals().all(func(animal): return not animal.is_shown()), "an empty log")

func _test_cursors(runner: Node, harness: Harness) -> void:
	var screen = harness.screen()
	var strip = Vector2i(harness.point_of("exit"))
	var button = Vector2i(harness.point_of("button_0"))
	runner.assert_true(screen.cursor_at(strip) == 8 and screen.cursor_at(button) == 2, "while telling")
	harness.wait()
	runner.assert_true(screen.cursor_at(strip) == 8 and screen.cursor_at(button) == 3, "while waiting")
	runner.assert_true(screen.cursor_at(Vector2i(harness.point_of("progress"))) == 3 and screen.cursor_at(Vector2i(60, 45)) == 3, "progress and Babs")
	runner.assert_true(screen.cursor_at(Vector2i(300, 200)) == 2, "background")
	harness.click_spot("babs")
	runner.assert_true(harness.state() == State.SPEAKING and screen.cursor_at(button) == 2 and screen.cursor_at(strip) == 8, "while speaking")

func _test_exits(runner: Node, harness: Harness) -> void:
	for way in ["strip", "escape", "back"]:
		for moment in ["telling", "waiting", "throw", "claw"]:
			if moment != "telling":
				harness.wait()
				harness.clear_lines()
			if moment == "throw":
				harness.park(0, 2, RrfAnimalRiddlesMachine.FLAP_LEFT - 84)
				harness.button(0)
			elif moment == "claw":
				harness.throw_to_log(0, false, 0)
				harness.step(12)
			match way:
				"strip":
					harness.click_spot("exit")
				"escape":
					harness.key(KEY_ESCAPE)
				"back":
					harness.module.handle_back()
			harness.step(CHANGE_TICKS)
			runner.assert_true(harness.module.current_screen == "workshop" and harness.host.sound_pool.playing_handles().all(func(handle): return harness.host.sound_pool._voices.all(func(voice): return voice == null or voice.key != RrfAssets.ANIMAL_RIDDLES_LOOP_SOUND)), way + " leaves from " + moment)
			harness.arrive()

func _test_levels(runner: Node, harness: Harness) -> void:
	var rules = harness.screen().rules
	runner.assert_true(rules.clues().size() == 1, "one clue at level 1")
	for ii in 6:
		harness.module.session.count_round(SCREEN_NAME)
	harness.module.replace_screen("workshop")
	harness.step(CHANGE_TICKS)
	harness.arrive()
	runner.assert_true(harness.screen().rules.clues().size() == 2, "two clues at level 3, dealt on entry")

func _test_keys(runner: Node, harness: Harness) -> void:
	harness.wait()
	for keycode in [KEY_ENTER, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_A, KEY_BACKSPACE]:
		harness.key(keycode)
	runner.assert_true(harness.state() == State.WAITING and harness.effects().is_empty() and not harness.talk().is_speaking(), "keys do nothing")
