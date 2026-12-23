extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")

const SAVE_DIRECTORY = "user://test_rrf_opening/"
const PACK_PATH = "res://retail/rrf.tlczip"
const WAIT_TICKS = 10
const COPYRIGHT_TICKS = 50
const MAX_PICTURE_FRAMES = 600
const Step = RrfOpeningScreen.Step

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: RrfModule
	var requested: Array = []

	func _module() -> TlcShellModule:
		return module

	func opening() -> RrfOpeningScreen:
		return module.flow.base_screen() as RrfOpeningScreen

	func movie() -> String:
		var stream = host.movie_player.player.stream
		return stream.file if stream != null else ""

	func finish_movie() -> void:
		host.movie_player.player.finished.emit()

	func at_sign_in() -> bool:
		var screen = module.flow.base_screen()
		return screen is RrfSignInScreen

	func reach(target: Step) -> void:
		if opening().step == Step.FIRST_WAIT:
			step(WAIT_TICKS)
		while opening().step < target:
			if opening().step == Step.COPYRIGHT:
				press(KEY_ENTER)
			else:
				finish_movie()

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	_test_order(runner)
	await _test_copyright_line(runner)
	_test_skips(runner)
	_test_sign_in_keys(runner)
	_test_other_keys(runner)
	_test_leaving(runner)

func _open(runner: Node) -> Harness:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var harness = Harness.new()
	harness.attach(runner, "rrf", ShellTestSupport.SharedPacks.open_path(PACK_PATH), SAVE_DIRECTORY, RrfAssets.NATIVE_SIZE)
	harness.module = RrfModule.new()
	harness.start_module()
	return harness

func _close(harness: Harness) -> void:
	harness.stop()
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)

func _entry(harness: Harness, field: String) -> String:
	return RrfAssets.movie_entry(harness.module.words().table(RrfAssets.TABLE_OPENING)[field])

func _playing(harness: Harness, field: String) -> bool:
	return harness.host.movie_player.is_playing() and harness.movie() == harness.pack.cache_entry(_entry(harness, field))

func _test_order(runner: Node) -> void:
	var harness = _open(runner)
	harness.step(WAIT_TICKS - 1)
	runner.assert_true(harness.opening().step == Step.FIRST_WAIT and not harness.host.movie_player.is_playing() and not harness.host.movie_player.visible, "the opening starts with 10 ticks of black")
	runner.assert_true(harness.module.cursors.is_hidden, "the opening hides the cursor")
	harness.step()
	runner.assert_true(_playing(harness, RrfAssets.OPENING_FIELD_COMPANY_LOGO), "the company logo starts on the tenth tick")
	runner.assert_true(harness.host.movie_player.get_parent() == harness.viewport, "the movie plays inside the game viewport")
	harness.finish_movie()
	runner.assert_true(_playing(harness, RrfAssets.OPENING_FIELD_LOGO) and harness.module.cursors.is_hidden, "the logo follows the company logo")
	harness.finish_movie()
	runner.assert_true(harness.opening().step == Step.COPYRIGHT, "the copyright line follows the logo")
	harness.step(COPYRIGHT_TICKS)
	runner.assert_true(_playing(harness, RrfAssets.OPENING_FIELD_OPENER) and harness.opening().copyright_line == null, "the opener follows the copyright line")
	harness.finish_movie()
	harness.step()
	runner.assert_true(harness.at_sign_in() and not harness.module.cursors.is_hidden and not harness.host.movie_player.visible, "the opener leads to sign-in with the cursor shown")
	harness.module.go_back()
	harness.step()
	runner.assert_true(harness.exit_count == 1, "nothing leads back to the opening")
	_close(harness)

func _test_copyright_line(runner: Node) -> void:
	var harness = _open(runner)
	harness.reach(Step.LOGO)
	var player = harness.host.movie_player
	for ii in MAX_PICTURE_FRAMES:
		if player.has_picture():
			break
		await runner.get_tree().process_frame
	harness.finish_movie()
	var line = harness.opening().copyright_line
	runner.assert_true(player.visible and player.held_frame() != null, "the last frame of the logo is held")
	runner.assert_true(line != null and line.is_visible_in_tree() and line.line_count == 2, "the copyright line shows two lines over it")
	var ink = line.texture.get_image().get_used_rect()
	var drawn = Rect2i(Vector2i(line.position) + ink.position, ink.size)
	runner.assert_true(RrfAssets.OPENING_COPYRIGHT_RECT.encloses(drawn) and drawn.position.x - RrfAssets.OPENING_COPYRIGHT_RECT.position.x < 4, "the copyright line is left aligned in its rectangle, got " + str(drawn))
	harness.step(COPYRIGHT_TICKS - 1)
	runner.assert_true(harness.opening().step == Step.COPYRIGHT, "the copyright line stays for 50 ticks")
	harness.step()
	runner.assert_true(_playing(harness, RrfAssets.OPENING_FIELD_OPENER) and player.held_frame() == null, "the opener starts from black after 50 ticks")
	_close(harness)

func _test_skips(runner: Node) -> void:
	var letter = EngineTestSupport.key_press(KEY_A)
	letter.unicode = "a".unicode_at(0)
	var inputs = {"a click": EngineTestSupport.mouse_press(Vector2(10, 10)), "a right press": EngineTestSupport.mouse_press(Vector2(600, 400), MOUSE_BUTTON_RIGHT), "the letter A": letter}
	for input_name in inputs:
		var harness = _open(runner)
		harness.module.flow.handle_input(inputs[input_name])
		harness.step(WAIT_TICKS)
		runner.assert_true(harness.opening().step == Step.COMPANY_LOGO, input_name + " in the first wait is dropped")
		var reached: Array = []
		for ii in 3:
			harness.module.flow.handle_input(inputs[input_name])
			reached.append(harness.opening().step if harness.opening() != null else Step.DONE)
		runner.assert_true(reached == [Step.LOGO, Step.OPENER, Step.DONE], input_name + " ends only the current movie and skips the copyright line, got " + str(reached))
		harness.step()
		runner.assert_true(harness.at_sign_in(), input_name + " through the opener reaches sign-in")
		_close(harness)
	var harness = _open(runner)
	harness.reach(Step.COPYRIGHT)
	harness.click(Vector2(10, 10))
	runner.assert_true(harness.opening().step == Step.OPENER, "a click ends the copyright line")
	_close(harness)

func _test_sign_in_keys(runner: Node) -> void:
	for keycode in [KEY_ESCAPE, KEY_SPACE]:
		for target in [Step.FIRST_WAIT, Step.COMPANY_LOGO, Step.LOGO, Step.OPENER]:
			var harness = _open(runner)
			if target != Step.FIRST_WAIT:
				harness.reach(target)
			harness.press(keycode)
			harness.step(WAIT_TICKS if target == Step.FIRST_WAIT else 1)
			runner.assert_true(harness.at_sign_in() and not harness.host.movie_player.visible, OS.get_keycode_string(keycode) + " reaches sign-in from " + Step.find_key(target))
			_close(harness)
		var harness = _open(runner)
		harness.reach(Step.COPYRIGHT)
		harness.press(keycode)
		runner.assert_true(harness.opening().step == Step.OPENER, OS.get_keycode_string(keycode) + " ends only the copyright line")
		_close(harness)
	var harness = _open(runner)
	harness.reach(Step.COPYRIGHT)
	harness.module.handle_back()
	harness.step()
	runner.assert_true(harness.at_sign_in(), "Android back during the copyright line reaches sign-in")
	_close(harness)

func _test_other_keys(runner: Node) -> void:
	for keycode in [KEY_ENTER, KEY_LEFT, KEY_F1, KEY_BACKSPACE]:
		var harness = _open(runner)
		harness.reach(Step.COMPANY_LOGO)
		var unchanged = true
		for target in [Step.COMPANY_LOGO, Step.LOGO, Step.OPENER]:
			harness.reach(target)
			harness.press(keycode)
			unchanged = unchanged and harness.opening().step == target
		runner.assert_true(unchanged, OS.get_keycode_string(keycode) + " does nothing during a movie")
		_close(harness)
		harness = _open(runner)
		harness.reach(Step.COPYRIGHT)
		harness.press(keycode)
		runner.assert_true(harness.opening().step == Step.OPENER, OS.get_keycode_string(keycode) + " ends the copyright line")
		_close(harness)

func _test_leaving(runner: Node) -> void:
	for target in [Step.LOGO, Step.COPYRIGHT]:
		var harness = _open(runner)
		harness.reach(target)
		var player = harness.host.movie_player
		var screen = harness.opening()
		harness.module.shutdown()
		runner.assert_true(not player.is_playing() and not player.visible and player.finished.get_connections().is_empty() and player.get_node_or_null("CopyrightLine") == null, "leaving during " + Step.find_key(target) + " releases the movie player")
		runner.assert_true(not is_instance_valid(screen) and DirAccess.get_files_at(SAVE_DIRECTORY).is_empty(), "leaving during " + Step.find_key(target) + " writes no profile file")
		_close(harness)
