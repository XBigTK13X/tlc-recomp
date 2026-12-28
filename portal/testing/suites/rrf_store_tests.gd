extends "res://testing/suites/rrf_treehouse_tests.gd"

const STORE_OUTSIDE = "week_days"
const STORE_EMPTY_POINT = Vector2i(380, 400)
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
		"_test_first_visit", "_test_beside",
		"_test_entries", "_test_idle",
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

func _test_idle(runner: Node, harness: Harness) -> void:
	_visited(harness)
	harness.arrive()
	runner.assert_true(harness.settle(), "the greeting ends")
	harness.step(IDLE_TICKS - 1)
	runner.assert_true(harness.screen().state == WAITING, "not before the time")
	harness.step()
	runner.assert_true(harness.screen().state == TALKING and harness.lines().size() == 3, "the idle hint has three lines")
