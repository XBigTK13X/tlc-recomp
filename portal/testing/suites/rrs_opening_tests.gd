extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")

const SAVE_DIRECTORY = "user://test_rrs_opening/"
const PACK_PATH = "res://retail/rrs.tlczip"
const MOVIE_COUNT = 3
const CENTER = Vector2(320, 240)

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: RrsModule

	func _module() -> TlcShellModule:
		return module

	func opening() -> RrsOpeningScreen:
		return module.flow.base_screen() as RrsOpeningScreen

	func movie() -> String:
		var player = host.movie_player
		return player.player.stream.file if player.is_playing() else ""

	func entry(movie_key: String) -> String:
		return pack.cache_entry(RrsAssets.movie_entry(movie_key))

	func finish_movie() -> void:
		host.movie_player.player.finished.emit()

	func at_sign_in() -> bool:
		return module.flow.base_screen() is RrsSignInScreen and not host.movie_player.visible

	func at_movie(index: int) -> void:
		while opening().movie_index < index:
			step()
			press(KEY_ENTER)
		step()

var movie_keys = [RrsAssets.OPENING_COMETS_MOVIE, RrsAssets.OPENING_INTRO_MOVIE, RrsAssets.OPENING_OPENS_MOVIE]

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	_test_natural_run(runner)
	_test_cuts(runner)
	_test_space(runner)
	_test_leaving(runner)
	_test_ignored_input(runner)
	_test_release(runner)

func _open(runner: Node) -> Harness:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var harness = Harness.new()
	harness.attach(runner, "rrs", ShellTestSupport.SharedPacks.open_path(PACK_PATH), SAVE_DIRECTORY, RrsAssets.NATIVE_SIZE)
	harness.module = RrsModule.new()
	harness.start_module()
	return harness

func _close(harness: Harness) -> void:
	harness.stop()
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)

func _test_natural_run(runner: Node) -> void:
	var harness = _open(runner)
	for index in MOVIE_COUNT:
		runner.assert_true(harness.movie() == harness.entry(movie_keys[index]), "uncut, " + movie_keys[index] + " plays in its turn")
		harness.finish_movie()
	harness.step()
	runner.assert_true(harness.at_sign_in(), "the last movie leads to sign_in")
	runner.assert_true(not harness.screens.any(func(path): return path.contains("transition")) and harness.screens.size() == 2 and harness.module.current_route.name == "sign_in", "sign_in opens without a transition")
	_close(harness)
	runner.assert_true(DirAccess.get_files_at(SAVE_DIRECTORY).is_empty(), "no profile file is written")

func _test_cuts(runner: Node) -> void:
	var tap = EngineTestSupport.mouse_press(CENTER)
	tap.device = InputEvent.DEVICE_ID_EMULATION
	var inputs = {
		"a click": EngineTestSupport.mouse_press(CENTER),
		"a tap": tap,
		"Enter": EngineTestSupport.key_press(KEY_ENTER),
	}
	for input_name in inputs:
		var harness = _open(runner)
		for index in range(1, MOVIE_COUNT):
			harness.step()
			harness.module.flow.handle_input(inputs[input_name])
			harness.module.flow.handle_input(inputs[input_name])
			runner.assert_true(harness.movie() == harness.entry(movie_keys[index]), input_name + " twice in a frame ends one movie, before " + movie_keys[index])
		harness.step()
		harness.module.flow.handle_input(inputs[input_name])
		harness.step()
		runner.assert_true(harness.at_sign_in(), input_name + " ends the last movie")
		_close(harness)

func _test_space(runner: Node) -> void:
	for index in MOVIE_COUNT:
		var harness = _open(runner)
		harness.at_movie(index)
		harness.press(KEY_SPACE)
		runner.assert_true(harness.opening().movie_index == index and harness.movie() == "", "Space during " + movie_keys[index] + " requests no later movie")
		harness.step()
		runner.assert_true(harness.at_sign_in(), "Space during " + movie_keys[index] + " opens sign_in")
		_close(harness)

func _test_leaving(runner: Node) -> void:
	for index in MOVIE_COUNT:
		for back in [false, true]:
			var harness = _open(runner)
			harness.at_movie(index)
			if back:
				harness.module.handle_back()
			else:
				harness.press(KEY_ESCAPE)
			var label = ("back" if back else "Escape") + " during " + movie_keys[index]
			runner.assert_true(harness.module.flow.overlays().is_empty() and harness.movie() == "", label + " stops the movie without a dialog")
			harness.step()
			runner.assert_true(harness.exit_count == 1, label + " leaves the game")
			_close(harness)

func _test_ignored_input(runner: Node) -> void:
	var harness = _open(runner)
	harness.step()
	var print_chord = EngineTestSupport.key_press(KEY_P)
	print_chord.ctrl_pressed = true
	for event in [EngineTestSupport.key_press(KEY_A), EngineTestSupport.key_press(KEY_LEFT), EngineTestSupport.key_press(KEY_TAB), print_chord]:
		harness.module.flow.handle_input(event)
	harness.step()
	runner.assert_true(harness.opening() != null and harness.opening().movie_index == 0 and harness.movie() == harness.entry(movie_keys[0]) and harness.module.flow.overlays().is_empty(), "a letter, an arrow, Tab, and Ctrl+P do nothing")
	runner.assert_true(harness.module.cursors.is_hidden, "a key hides the cursor")
	var motion = InputEventMouseMotion.new()
	motion.position = CENTER
	harness.module.flow.handle_input(motion)
	runner.assert_true(not harness.module.cursors.is_hidden, "moving the mouse shows the cursor")
	var music_chord = EngineTestSupport.key_press(KEY_M)
	music_chord.ctrl_pressed = true
	harness.module.flow.handle_input(music_chord)
	runner.assert_true(not harness.module.session.music_enabled and harness.movie() == harness.entry(movie_keys[0]), "Ctrl+M turns the music setting off and the movie goes on")
	_close(harness)

func _test_release(runner: Node) -> void:
	var harness = _open(runner)
	harness.at_movie(1)
	var player = harness.host.movie_player
	harness.module.show_screen("world")
	harness.step()
	runner.assert_true(not player.is_playing() and not player.visible and player.finished.get_connections().is_empty(), "leaving in mid-movie releases the movie player")
	_close(harness)
