extends "res://testing/suites/rrf_treehouse_tests.gd"

const STORE_OUTSIDE = "week_days"
const STORE_EMPTY_POINT = Vector2i(380, 400)
const HINT_COUNT = 4

class StoreHarness:
	extends Harness

	func arrive(origin: String = STORE_OUTSIDE) -> void:
		module.replace_screen(origin)
		step(CHANGE_TICKS)
		module.replace_screen("store")
		step(CHANGE_TICKS - 1)

	func wait(origin: String = STORE_OUTSIDE) -> void:
		arrive(origin)
		press(KEY_SPACE)

	func table() -> Dictionary:
		return module.words().table(RrfAssets.TABLE_STORE)

	func character(character_name: String) -> RrfCharacter:
		return screen().talk.characters[character_name]

func test_names() -> Array:
	return [
		"_test_first_visit", "_test_variants", "_test_done", "_test_regions", "_test_hints", "_test_beside",
		"_test_entries", "_test_farewell", "_test_idle", "_test_music", "_test_back",
	]

func _open(runner: Node) -> Harness:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var harness = StoreHarness.new()
	harness.attach(runner, "rrf", ShellTestSupport.SharedPacks.open_path(PACK_PATH), SAVE_DIRECTORY, RrfAssets.NATIVE_SIZE)
	harness.module = RrfModule.new()
	harness.start_module()
	harness.module.random_pick.random.seed = SEED
	harness.module.session.create_profile(PLAYER_NAME)
	harness.module.session.sign_in(PLAYER_NAME)
	return harness

func _visited(harness: Harness) -> void:
	harness.module.session.clear_first_visit("store")

func _fresh_profile(harness: Harness) -> void:
	harness.module.session.delete_profile(PLAYER_NAME)
	harness.module.session.create_profile(PLAYER_NAME)
	harness.module.session.sign_in(PLAYER_NAME)

func _test_first_visit(runner: Node, harness: Harness) -> void:
	harness.arrive()
	var screen = harness.screen()
	var first_clip = harness.module.clips().clip(str(harness.table().first_visit[0].clip))
	runner.assert_true(screen.is_first_greeting and harness.lines() == harness.table().first_visit, "the first visit plays its lines in table order")
	runner.assert_true(harness.character("rabbit").pose == first_clip.track.pose_at(0) and harness.character("papa_bear").pose == 0 and harness.character("cub").pose == 0, "the rabbit comes in with the first clip and the bears stand in pose 0")
	for region in RrfAssets.STORE_REGIONS:
		harness.click_spot(region.spot)
	harness.press(KEY_SPACE)
	harness.ctrl_p()
	runner.assert_true(screen.state == GREETING and screen.is_first_greeting and harness.module.flow.overlays().is_empty() and harness.module.current_screen == "store", "the first greeting is locked")
	harness.move_to(Vector2i(475, 200))
	screen.ambient.attempt()
	harness.speak_step()
	runner.assert_true(screen.ambient.entries.all(func(entry): return entry.is_waiting()) and screen.ambient.last_index == -1, "no ambient entry reacts")
	var starts = 0
	var was_busy = false
	for ii in SPEECH_TICK_LIMIT:
		if screen.state == WAITING:
			break
		var is_busy: bool = screen.talk.beside_queue.is_busy()
		if is_busy and not was_busy:
			starts += 1
			runner.assert_true(screen.talk.main_queue.is_busy(), "a line beside starts with the next line")
		was_busy = is_busy
		harness.speak_step()
	runner.assert_true(starts == 2, "two lines play beside, got " + str(starts))
	runner.assert_true(screen.state == WAITING and not harness.module.session.is_first_visit("store"), "the greeting clears the flag")
	runner.assert_true(screen.talk.characters.values().all(func(character): return character.pose == 0), "all three rest")
	var reloaded = RrfSession.load_from(SAVE_DIRECTORY, harness.module.session.clock_table)
	reloaded.sign_in(PLAYER_NAME)
	runner.assert_true(not reloaded.is_first_visit("store"), "the cleared flag is saved")

func _test_variants(runner: Node, harness: Harness) -> void:
	_visited(harness)
	for origin in [STORE_OUTSIDE, "word_problems", "coin_counter"]:
		var from_outside = origin == STORE_OUTSIDE
		var variants: Array = harness.table().arrivals if from_outside else harness.table().returns
		var said: Array = []
		for ii in 4:
			harness.arrive(origin)
			said.append(variants.find(harness.lines()))
			if from_outside:
				var first_clip = harness.module.clips().clip(str(harness.lines()[0].clip))
				runner.assert_true(harness.lines()[0].speaker == "rabbit" and harness.character("rabbit").pose == first_clip.track.pose_at(0), "an arrival starts with the rabbit coming in")
			else:
				runner.assert_true(harness.character("rabbit").pose == 0, "a return finds the rabbit standing")
		runner.assert_true(not said.has(-1) and said.slice(0, 3).all(func(index): return said.slice(0, 3).count(index) == 1) and said[3] == said[0], origin + " cycles its three variants " + str(said))

func _test_done(runner: Node, harness: Harness) -> void:
	for counts in [[8, 4, true], [8, 3, false], [7, 4, false]]:
		_fresh_profile(harness)
		_visited(harness)
		for ii in counts[0]:
			harness.module.session.count_round("word_problems")
		for ii in counts[1]:
			harness.module.session.count_round("coin_counter")
		harness.arrive()
		runner.assert_true((harness.lines() == harness.table().arrivals_done) == counts[2], str(counts) + " arrival")
		harness.arrive("coin_counter")
		runner.assert_true((harness.lines() == harness.table().returns_done) == counts[2], str(counts) + " return")

func _test_regions(runner: Node, harness: Harness) -> void:
	_visited(harness)
	harness.arrive()
	var screen = harness.screen()
	runner.assert_true(screen.cursor_at(Vector2i(600, 400)) == RrfAssets.CursorNumber.ARROW, "the arrow shows while anyone speaks")
	harness.press(KEY_SPACE)
	for expected in [
		[Vector2i(148, 229), "rabbit", 3], [Vector2i(350, 100), "papa_bear", 3], [Vector2i(410, 100), "papa_bear", 3],
		[Vector2i(480, 150), "cub", 3], [Vector2i(200, 50), "second", 4], [Vector2i(600, 400), "first", 6],
		[Vector2i(20, 200), "exit", 10], [STORE_EMPTY_POINT, "background", 2],
	]:
		runner.assert_true(screen.hotspots.spot_at(Vector2(expected[0])) == expected[1] and screen.cursor_at(expected[0]) == expected[2], str(expected[0]) + " is " + expected[1])

func _test_hints(runner: Node, harness: Harness) -> void:
	_visited(harness)
	harness.wait()
	var said: Array = []
	for ii in HINT_COUNT + 1:
		harness.click_spot("cub")
		said.append(harness.table().hints.cub.find(harness.lines()))
		harness.settle()
	runner.assert_true(said.slice(0, HINT_COUNT).all(func(index): return index >= 0 and said.slice(0, HINT_COUNT).count(index) == 1) and said[HINT_COUNT] == said[0], "four different cub lines, then the first " + str(said))
	harness.click_spot("rabbit")
	runner.assert_true(harness.screen().state == TALKING and harness.lines() == harness.table().hints.rabbit[0], "the rabbit hints")

func _test_beside(runner: Node, harness: Harness) -> void:
	_visited(harness)
	harness.wait()
	var screen = harness.screen()
	harness.click_spot("papa_bear")
	runner.assert_true(screen.talk.beside_queue.is_busy() and screen.talk.main_queue.is_busy(), "the cub moves in the tick papa bear speaks")
	harness.click(Vector2(STORE_EMPTY_POINT))
	runner.assert_true(screen.state == WAITING and not screen.talk.beside_queue.is_busy() and not screen.talk.main_queue.is_busy(), "a background click ends both")
	harness.click_spot("papa_bear")
	runner.assert_true(harness.settle() and screen.talk.beside_queue.is_busy(), "the screen waits while the cub goes on")

func _test_entries(runner: Node, harness: Harness) -> void:
	_visited(harness)
	for target in [["first", "word_problems"], ["second", "coin_counter"]]:
		harness.wait()
		harness.click_spot(target[0])
		var screen = harness.screen()
		runner.assert_true(screen.state == RrfInsideScreen.State.ENTERING and harness.lines() == harness.table().entries[target[1]], target[1] + " has a voice first")
		for ii in SPEECH_TICK_LIMIT:
			if harness.module.current_screen != "store":
				break
			harness.finish_voices([screen.music_handle])
			harness.step()
		runner.assert_true(harness.module.current_screen == target[1], "then " + target[1])
		harness.wait()
		harness.click_spot(target[0])
		harness.click_spot("exit")
		harness.step(CHANGE_TICKS)
		runner.assert_true(harness.module.current_screen == target[1], "a second click goes straight to " + target[1])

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
	runner.assert_true(harness.module.current_screen == "store" and harness.character("rabbit").pose == RrfCharacter.NO_POSE, "the rabbit is hidden for one tick")
	harness.step()
	harness.step(CHANGE_TICKS)
	var trip = harness.module.trip
	runner.assert_true(harness.module.current_screen == "travel" and trip.destination == "hub" and trip.movie.get_file() == "ptrunout", "the way home is the return movie")
	harness.wait()
	harness.click_spot("exit")
	harness.click(Vector2(STORE_EMPTY_POINT))
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.current_screen == "travel", "a click in the farewell leaves at once")

func _test_idle(runner: Node, harness: Harness) -> void:
	_visited(harness)
	harness.arrive()
	runner.assert_true(harness.settle(), "the greeting ends")
	harness.step(IDLE_TICKS - 1)
	runner.assert_true(harness.screen().state == WAITING, "not before the time")
	harness.step()
	runner.assert_true(harness.screen().state == TALKING and harness.lines().size() == 3, "the idle hint has three lines")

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
	runner.assert_true(harness.song_plays() and screen.music_handle != handle, "and it starts over")
	var restarted = screen.music_handle
	harness.click_spot("first")
	harness.click_spot("first")
	harness.step(CHANGE_TICKS)
	runner.assert_true(not harness.host.sound_pool.is_active(restarted), "leaving stops it")

func _test_back(runner: Node, harness: Harness) -> void:
	_visited(harness)
	harness.wait()
	harness.module.handle_back()
	runner.assert_true(harness.screen().state == FAREWELL, "back says farewell while waiting")
	harness.press(KEY_ESCAPE)
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.current_screen == "travel", "back in the farewell leaves")
	harness.wait()
	harness.click_spot("cub")
	harness.press(KEY_ESCAPE)
	runner.assert_true(harness.screen().state == FAREWELL and harness.lines() == harness.table().farewell, "back cuts a hint and says farewell")
	harness.wait()
	harness.click_spot("first")
	harness.press(KEY_ESCAPE)
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.current_screen == "word_problems", "back in the entry voice goes in")
	_fresh_profile(harness)
	harness.arrive()
	harness.module.handle_back()
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.is_asking() and harness.screen().state == OVERLAY and not harness.song_plays(), "back in the first greeting asks and stops the song")
	var handle = harness.screen().music_handle
	harness.press(KEY_N)
	harness.step_until(func():
		harness.finish_voices()
		return harness.module.flow.overlays().is_empty(), 100)
	runner.assert_true(harness.screen().state == GREETING and harness.screen().music_handle != handle, "no goes on and starts the song over")
