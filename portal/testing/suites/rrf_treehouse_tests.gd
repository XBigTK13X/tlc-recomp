extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")

const SAVE_DIRECTORY = "user://test_rrf_treehouse/"
const PACK_PATH = "res://retail/rrf.tlczip"
const CHANGE_TICKS = 2
const SPEECH_TICK_LIMIT = 700
const SEED = 11
const PLAYER_NAME = "Amy"
const IDLE_TICKS = 500
const OUTSIDE = "picture_spelling"
const EMPTY_POINT = Vector2i(320, 10)
const CLOCK_POINT = Vector2i(374, 80)
const GREETING = RrfInsideScreen.State.GREETING
const WAITING = RrfInsideScreen.State.WAITING
const TALKING = RrfInsideScreen.State.TALKING
const FAREWELL = RrfInsideScreen.State.FAREWELL
const OVERLAY = RrfInsideScreen.State.OVERLAY

class SyntheticPlace:
	extends RrfInsideTreehouse

	func _init() -> void:
		super()
		characters["cat"] = {FIELD_SHEET: RrfAssets.TREEHOUSE_OWL_SHEET, FIELD_LAYER: 8, FIELD_REST_POSE: 2, FIELD_FIRST_VISIT_POSE: 0}
		characters[RABBIT][FIELD_REST_POSE] = 1
		regions = [{"spot": "cat", "target": "cat", "rect": Rect2i(0, 0, 50, 50), "cursor": 3}] + regions
		clears_beside_on_input = true
		restarts_idle_after_greeting = true

	func table(screen: RrfScreen) -> Dictionary:
		var copy: Dictionary = screen.words().table(table_name).duplicate(true)
		copy.hints["cat"] = copy.hints[OWL]
		copy.entries["missing_words"] = copy.returns[0]
		return copy

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: RrfModule

	func _module() -> TlcShellModule:
		return module

	func screen() -> RrfInsideScreen:
		return module.flow.base_screen() as RrfInsideScreen

	func arrive(origin: String = OUTSIDE) -> void:
		module.replace_screen(origin)
		step(CHANGE_TICKS)
		module.replace_screen("treehouse")
		step(CHANGE_TICKS - 1)

	func speak_step() -> void:
		finish_voices([screen().music_handle])
		step()

	func settle() -> bool:
		for ii in SPEECH_TICK_LIMIT:
			if screen().state == RrfInsideScreen.State.WAITING:
				return true
			speak_step()
		return false

	func wait(origin: String = OUTSIDE) -> void:
		arrive(origin)
		press(KEY_SPACE)

	func click_spot(spot_name: String) -> void:
		click(Vector2(screen().hotspots.spot_rect(spot_name).get_center()))

	func move_to(point: Vector2i) -> void:
		var event = InputEventMouseMotion.new()
		event.position = Vector2(point)
		module.flow.handle_input(event)

	func ctrl_p() -> void:
		var chord = EngineTestSupport.key_press(KEY_P)
		chord.ctrl_pressed = true
		module.flow.handle_input(chord)
		step(CHANGE_TICKS)

	func table() -> Dictionary:
		return module.words().table(RrfAssets.TABLE_TREEHOUSE)

	func lines() -> Array:
		return screen().talk.lines

	func rabbit() -> RrfCharacter:
		return screen().talk.characters.rabbit

	func owl() -> RrfCharacter:
		return screen().talk.characters.owl

	func song_plays() -> bool:
		return host.sound_pool.is_active(screen().music_handle)

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	for test_name in test_names():
		var harness = _open(runner)
		call(test_name, runner, harness)
		harness.stop()

func test_names() -> Array:
	return [
		"_test_first_visit", "_test_variants", "_test_done", "_test_interrupts", "_test_regions", "_test_hints",
		"_test_farewell", "_test_idle", "_test_music", "_test_board", "_test_back", "_test_synthetic",
	]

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

func _visited(harness: Harness) -> void:
	harness.module.session.clear_first_visit("treehouse")

func _test_first_visit(runner: Node, harness: Harness) -> void:
	harness.arrive()
	var screen = harness.screen()
	var first_clip = harness.module.clips().clip(str(harness.table().first_visit[0].clip))
	runner.assert_true(screen.is_first_greeting and harness.lines() == harness.table().first_visit, "the first visit plays its lines in table order")
	runner.assert_true(harness.owl().pose == 0 and harness.rabbit().pose == first_clip.track.pose_at(0), "the owl starts in pose 0 and the rabbit with its first clip")
	for region in RrfAssets.TREEHOUSE_REGIONS:
		harness.click_spot(region.spot)
	harness.press(KEY_SPACE)
	harness.ctrl_p()
	runner.assert_true(screen.state == GREETING and screen.is_first_greeting and harness.module.flow.overlays().is_empty() and harness.module.current_screen == "treehouse", "the first greeting is locked")
	harness.move_to(CLOCK_POINT)
	screen.ambient.attempt()
	harness.speak_step()
	runner.assert_true(screen.ambient.entries[1].is_waiting() and screen.ambient.last_index == -1, "no ambient entry reacts to the pointer or the timer")
	var overlapped = false
	for ii in SPEECH_TICK_LIMIT:
		if screen.state == WAITING:
			break
		overlapped = overlapped or (screen.talk.beside_queue.is_busy() and screen.talk.main_queue.is_busy())
		if ii == 60:
			var running = screen.ambient.entries[5]
			runner.assert_true(running.step_index == 0 and running.frame == running.frame_count(), "the running entry plays one step and stands")
		harness.speak_step()
	runner.assert_true(overlapped, "the line beside the rest runs together with the next")
	runner.assert_true(screen.state == WAITING and not harness.module.session.is_first_visit("treehouse"), "the greeting clears the flag")
	runner.assert_true(harness.owl().pose == 2 and harness.rabbit().pose == 0, "both characters rest")
	var reloaded = RrfSession.load_from(SAVE_DIRECTORY, harness.module.session.clock_table)
	reloaded.sign_in(PLAYER_NAME)
	runner.assert_true(not reloaded.is_first_visit("treehouse"), "the cleared flag is saved")

func _test_variants(runner: Node, harness: Harness) -> void:
	_visited(harness)
	for origin in [OUTSIDE, "missing_words"]:
		var from_outside = origin == OUTSIDE
		var variants: Array = harness.table().arrivals if from_outside else harness.table().returns
		var said: Array = []
		for ii in 4:
			harness.arrive(origin)
			said.append(variants.find(harness.lines()))
			if from_outside:
				var first_clip = harness.module.clips().clip(str(harness.lines()[0].clip))
				runner.assert_true(harness.lines()[0].speaker == "rabbit" and harness.rabbit().pose == first_clip.track.pose_at(0), "an arrival starts with the rabbit coming in")
			else:
				runner.assert_true(harness.rabbit().pose == 0, "a return finds the rabbit standing")
		runner.assert_true(not said.has(-1) and said.slice(0, 3).all(func(index): return said.slice(0, 3).count(index) == 1) and said[3] == said[0], origin + " cycles its three variants " + str(said))

func _test_done(runner: Node, harness: Harness) -> void:
	_visited(harness)
	for counts in [[8, 4, true], [8, 3, false], [7, 4, false]]:
		harness.module.session.delete_profile(PLAYER_NAME)
		harness.module.session.create_profile(PLAYER_NAME)
		harness.module.session.sign_in(PLAYER_NAME)
		_visited(harness)
		for ii in counts[0]:
			harness.module.session.count_round("missing_words")
		for ii in counts[1]:
			harness.module.session.count_round("word_blends")
		harness.arrive(OUTSIDE)
		runner.assert_true((harness.lines() == harness.table().arrivals_done) == counts[2], str(counts) + " arrival")
		harness.arrive("word_blends")
		runner.assert_true((harness.lines() == harness.table().returns_done) == counts[2], str(counts) + " return")

func _test_interrupts(runner: Node, harness: Harness) -> void:
	_visited(harness)
	harness.arrive()
	harness.click(Vector2(EMPTY_POINT))
	runner.assert_true(harness.screen().state == WAITING and not harness.screen().talk.is_speaking(), "a background click only cuts")
	for target in [["first", "missing_words"], ["second", "word_blends"]]:
		harness.arrive()
		harness.click_spot(target[0])
		harness.step(CHANGE_TICKS)
		runner.assert_true(harness.module.current_screen == target[1], target[0] + " cuts and leaves")

func _test_regions(runner: Node, harness: Harness) -> void:
	_visited(harness)
	harness.arrive()
	var screen = harness.screen()
	runner.assert_true(screen.cursor_at(Vector2i(460, 300)) == RrfAssets.CursorNumber.ARROW, "the arrow shows while anyone speaks")
	harness.press(KEY_SPACE)
	for expected in [[Vector2i(260, 300), "rabbit", 3], [Vector2i(400, 200), "owl", 3], [Vector2i(20, 20), "second", 10], [Vector2i(500, 450), "first", 6], [Vector2i(170, 200), "exit", 9], [Vector2i(300, 20), "background", 2]]:
		runner.assert_true(screen.hotspots.spot_at(Vector2(expected[0])) == expected[1] and screen.cursor_at(expected[0]) == expected[2], expected[1] + " has its cursor")

func _test_hints(runner: Node, harness: Harness) -> void:
	_visited(harness)
	harness.wait()
	var rabbit_hints: Array = harness.table().hints.rabbit
	var said: Array = []
	for ii in 2:
		harness.click_spot("rabbit")
		said.append(rabbit_hints.find(harness.lines()))
		harness.settle()
	runner.assert_true(said.has(0) and said.has(1), "two clicks give both rabbit hints")
	harness.click_spot("owl")
	runner.assert_true(harness.lines() == harness.table().hints.owl[0] and harness.screen().state == TALKING, "the owl has one hint")
	harness.settle()
	var choices: Array = []
	for ii in 3:
		harness.screen().on_idle()
		choices.append(harness.lines()[0].speaker)
		harness.settle()
	runner.assert_true(choices[0] != choices[1] and choices[1] != choices[2], "idle alternates " + str(choices))

func _test_farewell(runner: Node, harness: Harness) -> void:
	_visited(harness)
	harness.wait()
	harness.click_spot("exit")
	var screen = harness.screen()
	runner.assert_true(screen.state == FAREWELL and harness.lines() == harness.table().farewell, "the exit says farewell")
	for ii in SPEECH_TICK_LIMIT:
		if not screen.talk.is_speaking():
			break
		harness.speak_step()
	runner.assert_true(harness.module.current_screen == "treehouse" and harness.rabbit().pose == RrfCharacter.NO_POSE, "the rabbit is hidden for one tick")
	harness.step()
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.current_screen == "travel" and harness.module.trip.destination == "hub" and harness.module.trip.kind == RrfTrip.Kind.HOMEWARD, "the way home is the return movie")
	harness.wait()
	harness.click_spot("exit")
	var rabbit = harness.rabbit()
	harness.click(Vector2(EMPTY_POINT))
	runner.assert_true(rabbit.pose != RrfCharacter.NO_POSE, "a click in the farewell does not hide the rabbit")
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.current_screen == "travel", "a click in the farewell leaves at once")

func _test_idle(runner: Node, harness: Harness) -> void:
	_visited(harness)
	harness.wait()
	harness.step(IDLE_TICKS - 1)
	harness.press(KEY_SPACE)
	harness.step()
	runner.assert_true(harness.screen().state == WAITING, "a key delays the idle hint")
	harness.step(IDLE_TICKS - 2)
	harness.move_to(EMPTY_POINT)
	runner.assert_true(harness.screen().state == WAITING, "not before the time")
	harness.step()
	runner.assert_true(harness.screen().state == TALKING, "a pointer movement does not delay it")

func _test_music(runner: Node, harness: Harness) -> void:
	_visited(harness)
	harness.wait()
	harness.step()
	var screen = harness.screen()
	runner.assert_true(harness.song_plays(), "the song loops")
	var handle = screen.music_handle
	harness.ctrl_p()
	runner.assert_true(screen.state == OVERLAY and not harness.host.sound_pool.is_active(handle), "the board stops it")
	harness.module.close_overlay_and_resume()
	harness.step(CHANGE_TICKS)
	runner.assert_true(screen.state == WAITING and harness.song_plays() and screen.music_handle != handle, "and it starts over")
	harness.click_spot("first")
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.host.sound_pool.playing_handles().is_empty(), "leaving stops it")

func _test_board(runner: Node, harness: Harness) -> void:
	_visited(harness)
	harness.wait()
	harness.click_spot("owl")
	harness.ctrl_p()
	var board = harness.module.flow.top_screen() as RrfOptionsBoard
	runner.assert_true(board != null and not harness.screen().talk.is_speaking(), "Ctrl+P in a hint cuts it and opens the board")
	board._finish(RrfOptionsRules.Result.RETURN)
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.current_screen == "travel" and harness.module.trip.destination == "hub", "the board's exit goes home without a farewell")

func _test_back(runner: Node, harness: Harness) -> void:
	_visited(harness)
	harness.wait()
	harness.module.handle_back()
	runner.assert_true(harness.screen().state == FAREWELL, "back says farewell while waiting")
	harness.press(KEY_ESCAPE)
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.current_screen == "travel", "back in the farewell leaves")
	harness.wait()
	harness.click_spot("owl")
	harness.press(KEY_ESCAPE)
	runner.assert_true(harness.screen().state == FAREWELL and harness.lines() == harness.table().farewell, "back cuts a hint and says farewell")
	harness.module.session.delete_profile(PLAYER_NAME)
	harness.module.session.create_profile(PLAYER_NAME)
	harness.module.session.sign_in(PLAYER_NAME)
	harness.arrive()
	var screen = harness.screen()
	harness.module.handle_back()
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.is_asking() and screen.state == OVERLAY, "back in the first greeting asks")
	var remaining: int = screen.talk.main_queue._items.size()
	harness.press(KEY_N)
	harness.step_until(func():
		harness.finish_voices()
		return harness.module.flow.overlays().is_empty(), 100)
	runner.assert_true(screen.state == GREETING and screen.talk.main_queue._items.size() < remaining, "no goes on with the next clip")

func _test_synthetic(runner: Node, harness: Harness) -> void:
	_visited(harness)
	var screen = RrfInsideScreen.new()
	screen.module = harness.module
	screen.place_config = SyntheticPlace.new()
	harness.module.flow.goto(screen)
	harness.step()
	runner.assert_true(screen.talk.characters.size() == 3, "three characters stand")
	harness.step(100)
	screen.talk.beside_queue.add_clip(harness.module.clips().clip(str(harness.table().farewell[0].clip)))
	harness.press(KEY_SPACE)
	runner.assert_true(screen.state == WAITING and not screen.talk.beside_queue.is_busy(), "input clears the second queue")
	runner.assert_true(screen.talk.characters.rabbit.pose == 1, "the rabbit rests in pose 1")
	harness.click_spot("cat")
	runner.assert_true(screen.state == TALKING, "the third character hints")
	harness.press(KEY_SPACE)
	harness.click_spot("first")
	runner.assert_true(screen.state == RrfInsideScreen.State.ENTERING, "a voice comes before the activity")
	for ii in SPEECH_TICK_LIMIT:
		if harness.module.current_screen == "missing_words":
			break
		harness.finish_voices([screen.music_handle])
		harness.step()
	runner.assert_true(harness.module.current_screen == "missing_words", "then the activity")
