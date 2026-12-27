extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")

const SAVE_DIRECTORY = "user://test_rrs_closing/"
const PACK_PATH = "res://retail/rrs.tlczip"
const PLAYER = "Closing Player"
const CENTER = Vector2(320, 240)
const ROOM_REGION_POINT = Vector2(330, 400)
const CLOSING_PLACE = 76
const CLOSING_VIEW = 4
const SECOND_VIEW = 2
const IDLE_TICKS = 20
const FAREWELL_LIMIT = 40

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: RrsModule

	func _module() -> TlcShellModule:
		return module

	func record() -> Dictionary:
		return module.session.record()

	func movie() -> String:
		var player = host.movie_player
		return player.player.stream.file if player.is_playing() else ""

	func entry(movie_key: String) -> String:
		return pack.cache_entry(RrsAssets.movie_entry(movie_key))

	func arrive_at(screen_name: String) -> void:
		var play_order = module.words().play_order()
		for place in play_order.size():
			if play_order[place].get("screen", "") == screen_name:
				record().place = place - 1
				break
		module.session.advance()

	func finish_movie() -> void:
		host.movie_player.player.finished.emit()

	func start_song(number: int = 1, world_view: int = 0) -> void:
		record().world_view = world_view
		module.replace_screen(RrsModule.SONG_SCREEN, number)
		step()

	func start_closing() -> void:
		record().world_view = CLOSING_VIEW
		arrive_at(RrsProgress.ENTRY_CLOSING)
		module.open_stop()
		step()

	func at(screen_name: String, overlay_count: int = 0) -> bool:
		return module.current_route.name == screen_name and module.flow.overlays().size() == overlay_count

	func asking() -> bool:
		return module.flow.top_screen() is RrsQuitQuestion

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	_test_movie_choice(runner)
	_test_song(runner)
	_test_door_song(runner)
	_test_cuts(runner)
	_test_song_exits(runner)
	_test_ignored_input(runner)
	_test_closing_exits(runner)
	_test_room_answers(runner)
	_test_room_waits(runner)
	_test_profile_after(runner)
	_test_release(runner)

func _open(runner: Node) -> Harness:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var harness = Harness.new()
	harness.attach(runner, "rrs", ShellTestSupport.SharedPacks.open_path(PACK_PATH), SAVE_DIRECTORY, RrsAssets.NATIVE_SIZE)
	harness.module = RrsModule.new()
	harness.start_module()
	harness.module.session.add_player(PLAYER)
	return harness

func _close(harness: Harness) -> void:
	harness.stop()
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)

func _chord(keycode: Key) -> InputEventKey:
	var event = EngineTestSupport.key_press(keycode)
	event.ctrl_pressed = true
	return event

func _test_movie_choice(runner: Node) -> void:
	var harness = _open(runner)
	var movies = harness.module.words().movies()
	var expected = [RrsAssets.TOWER_FIRST_SONG_MOVIE, RrsAssets.TOWER_FIRST_SONG_MOVIE, RrsAssets.TOWER_SECOND_SONG_MOVIE, RrsAssets.TOWER_SECOND_SONG_MOVIE, RrsAssets.CLOSING_MOVIE, RrsAssets.CLOSING_MOVIE]
	for world_view in expected.size():
		var number = world_view / 2 + 1
		runner.assert_true(RrsMovieScreen.movie_key(movies, world_view, number) == expected[world_view], "world view %d picks %s" % [world_view, expected[world_view]])
	for world_view in [2, 3]:
		runner.assert_true(RrsMovieScreen.movie_key(movies, world_view, 1) == RrsAssets.TOWER_FIRST_SONG_MOVIE, "song 1 asked for in room two is song 1")
	_close(harness)

func _test_song(runner: Node) -> void:
	var harness = _open(runner)
	harness.arrive_at(RrsProgress.ENTRY_SONG)
	runner.assert_true(harness.module.session.current_stop().screen == RrsProgress.ENTRY_SONG, "the player stands at a song")
	harness.start_song()
	runner.assert_true(harness.movie() == harness.entry(RrsAssets.TOWER_FIRST_SONG_MOVIE) and harness.record().finished == 0, "starting a song plays it and sets finished to 0")
	harness.finish_movie()
	harness.step()
	runner.assert_true(harness.at("tower_room") and harness.module.session.current_stop().screen == "tower_room", "the song's end opens the tower room, which is now the stop")
	_close(harness)

func _test_door_song(runner: Node) -> void:
	var harness = _open(runner)
	harness.record().place = 30
	var before = harness.record().duplicate(true)
	harness.start_song(2, SECOND_VIEW)
	harness.finish_movie()
	harness.step()
	var after = harness.record()
	runner.assert_true(harness.at("tower_room") and after.place == before.place and after.stage == before.stage and after.total_points == before.total_points, "a song from a door changes no progress and returns to the tower room")
	_close(harness)

func _test_cuts(runner: Node) -> void:
	var tap = EngineTestSupport.mouse_press(CENTER)
	tap.device = InputEvent.DEVICE_ID_EMULATION
	var inputs = {
		"a click": EngineTestSupport.mouse_press(CENTER),
		"a tap": tap,
		"Enter": EngineTestSupport.key_press(KEY_ENTER),
		"Space": EngineTestSupport.key_press(KEY_SPACE),
	}
	for input_name in inputs:
		for closing in [false, true]:
			var harness = _open(runner)
			if closing:
				harness.start_closing()
			else:
				harness.start_song()
			harness.module.flow.handle_input(inputs[input_name])
			harness.module.flow.handle_input(EngineTestSupport.key_press(KEY_ESCAPE))
			runner.assert_true(harness.movie() == "", input_name + " ends the movie")
			harness.step()
			var arrived = harness.at("closing_room", 1) if closing else harness.at("tower_room")
			runner.assert_true(arrived, input_name + " followed by Escape in one frame asks for one change")
			_close(harness)

func _test_song_exits(runner: Node) -> void:
	for back in [false, true]:
		var harness = _open(runner)
		harness.start_song()
		if back:
			harness.module.handle_back()
		else:
			harness.press(KEY_ESCAPE)
		harness.step()
		runner.assert_true(harness.at("tower_room", 1) and harness.asking() and harness.movie() == "", "Escape or back ends a song with the question over the tower room")
		harness.press(KEY_N)
		harness.step(2)
		runner.assert_true(harness.at("tower_room"), "No stays in the tower room")
		_close(harness)
	var harness = _open(runner)
	harness.start_song()
	harness.module.flow.handle_input(_chord(KEY_P))
	harness.step()
	runner.assert_true(harness.at("tower_room", 1) and harness.module.flow.top_screen() is RrsOptions, "Ctrl+P ends a song with the options board over the tower room")
	_close(harness)

func _test_ignored_input(runner: Node) -> void:
	var harness = _open(runner)
	harness.start_song()
	for keycode in [KEY_A, KEY_LEFT, KEY_TAB]:
		harness.press(keycode)
	harness.step()
	runner.assert_true(harness.at("song") and harness.movie() != "", "a letter, an arrow, and Tab do nothing")
	harness.module.flow.handle_input(_chord(KEY_M))
	runner.assert_true(not harness.module.session.music_enabled and harness.movie() != "", "Ctrl+M turns the music setting and the movie goes on")
	_close(harness)

func _test_closing_exits(runner: Node) -> void:
	var exits = {
		"the end": null,
		"a cut": EngineTestSupport.key_press(KEY_ENTER),
		"Escape": EngineTestSupport.key_press(KEY_ESCAPE),
		"Ctrl+P": _chord(KEY_P),
	}
	for exit_name in exits:
		var harness = _open(runner)
		harness.start_closing()
		runner.assert_true(harness.movie() == harness.entry(RrsAssets.CLOSING_MOVIE), "the closing stop plays the closing")
		if exits[exit_name] == null:
			harness.finish_movie()
		else:
			harness.module.flow.handle_input(exits[exit_name])
		harness.step()
		runner.assert_true(harness.at("closing_room", 1) and harness.asking(), exit_name + " of the closing leads to the room under one question")
		_close(harness)

func _enter_room(runner: Node) -> Harness:
	var harness = _open(runner)
	harness.start_closing()
	harness.finish_movie()
	harness.step()
	return harness

func _test_room_answers(runner: Node) -> void:
	for answer in [KEY_N, KEY_ESCAPE, KEY_BACK]:
		var harness = _enter_room(runner)
		if answer == KEY_BACK:
			harness.module.handle_back()
		else:
			harness.press(answer)
		harness.step(3)
		runner.assert_true(harness.at("sign_in"), "declining the question opens sign_in")
		_close(harness)
	var harness = _enter_room(runner)
	harness.press(KEY_Y)
	harness.step_until(func(): return harness.exit_count > 0, FAREWELL_LIMIT)
	runner.assert_true(harness.exit_count == 1, "Yes leaves the game after the farewell")
	_close(harness)

func _test_room_waits(runner: Node) -> void:
	var harness = _enter_room(runner)
	harness.finishes_sounds = false
	harness.press(KEY_TAB)
	harness.module.flow.handle_input(_chord(KEY_P))
	harness.click(ROOM_REGION_POINT)
	harness.step(IDLE_TICKS)
	runner.assert_true(harness.at("closing_room", 1) and harness.asking(), "behind the question the room asks for nothing and takes no input")
	_close(harness)

func _test_profile_after(runner: Node) -> void:
	var harness = _open(runner)
	var before = harness.record().duplicate(true)
	harness.start_closing()
	harness.finish_movie()
	harness.step()
	harness.press(KEY_N)
	harness.step(3)
	var after = harness.record()
	runner.assert_true(after.place == CLOSING_PLACE and after.finished == 0 and after.activity == -1, "the closing leaves place 76, finished 0, activity -1")
	runner.assert_true(after.stage == before.stage and after.total_points == before.total_points and after.rank == before.rank, "stage, total, and rank are unchanged")
	var loaded = RrsSession.load_from(SAVE_DIRECTORY, harness.module.words())
	runner.assert_true(loaded.choose_player(PLAYER) and loaded.record().finished == 0 and loaded.current_stop().screen == RrsProgress.ENTRY_CLOSING, "the saved player gets the closing again")
	_close(harness)

func _test_release(runner: Node) -> void:
	var harness = _open(runner)
	harness.start_song()
	var player = harness.host.movie_player
	harness.module.shutdown()
	runner.assert_true(not player.is_playing() and not player.visible and player.finished.get_connections().is_empty(), "leaving in mid-movie releases the movie player")
	var loaded = RrsSession.load_from(SAVE_DIRECTORY, harness.module.words())
	runner.assert_true(loaded.choose_player(PLAYER) and loaded.record().finished == 0, "leaving in mid-movie saves finished 0")
	_close(harness)
