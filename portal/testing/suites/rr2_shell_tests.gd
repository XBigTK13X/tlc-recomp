extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const ErrorCounter = preload("res://testing/suites/error_counter.gd")
const PACK_PATH = "res://retail/rr2.tlczip"
const SAVE_DIRECTORY = "user://test_rr2_shell/"
const BOOT_SCREEN = "res://game/rr2/screen/rr2_boot_screen.gd"
const PRESENTS_SCREEN = "res://game/rr2/screen/rr2_title_presents_screen.gd"
const STATION_SCREEN = "res://game/rr2/screen/rr2_title_station_screen.gd"
const SIGN_IN_SCREEN = "res://game/rr2/screen/sign_in_screen.gd"
const SCREEN_TICK_LIMIT = 800
const BOOT_PAUSE_TICKS = 30
const STATION_PAUSE_TICKS = 5
const BANNER_CEL = 23
const STATION_HELD = [29, Vector2i(112, -35)]
const CLICK_POINT = Vector2(256, 192)

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: Rr2Module
	var started: Array = []
	var sound_ticks = 0

	func play_ticks(count: int = 1) -> void:
		for ii in count:
			var key = host.sound.current_key()
			step()
			if not host.sound.is_playing():
				sound_ticks = 0
				continue
			if host.sound.current_key() != key or started.is_empty():
				started.append(host.sound.current_key())
				sound_ticks = 0
			sound_ticks += 1
			if sound_ticks >= ceili(pack.sound(host.sound.current_key()).get_length() * 10.0):
				host.sound.notify_playback_finished()

	func play_until(condition: Callable, limit: int) -> int:
		for ii in limit:
			if condition.call():
				return ii
			play_ticks()
		return -1

	func _module() -> TlcShellModule:
		return module

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	var counter = ErrorCounter.new()
	OS.add_logger(counter)
	_test_boot(runner)
	_test_presents(runner)
	_test_station(runner)
	_test_skips(runner)
	_test_quit(runner)
	await runner.get_tree().process_frame
	OS.remove_logger(counter)
	var errors = counter.messages.filter(func(message): return not message.begins_with("FAIL: "))
	runner.assert_true(errors.is_empty(), "the RR2 title sequence logs no errors " + str(errors))

func _harness(runner: Node) -> Harness:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var harness = Harness.new()
	harness.attach(runner, "rr2", ShellTestSupport.SharedPacks.open_path(PACK_PATH), SAVE_DIRECTORY)
	harness.module = Rr2Module.new()
	harness.start_module()
	harness.finishes_sounds = false
	return harness

func _offsets(actor: TlcActor) -> Array:
	return actor.drawn_cels.map(func(drawn): return [drawn.cel, drawn.position - actor.base_position])

func _test_boot(runner: Node) -> void:
	var harness = _harness(runner)
	var stage = harness.module.stage
	runner.assert_true(harness.base_script() == BOOT_SCREEN and stage.palette_key == Rr2Assets.BOOT_PALETTE and stage.background_key == Rr2Assets.BOOT_BACKGROUND and harness.host.sound.current_key() == Rr2Assets.BOOT_LOGO_SOUND, "RR2 starts on the logo with palette and background 500 and sound 5997")
	var logo: TlcActor = harness.module.flow.base_screen().logo
	var ticks_to_hold = harness.step_until(func(): return logo.state == TlcActor.ActorState.HELD, SCREEN_TICK_LIMIT)
	var banner = logo.drawn_cels.map(func(drawn): return [drawn.cel, drawn.position])
	runner.assert_true(ticks_to_hold > 0 and banner == [[BANNER_CEL, Rr2Assets.BOOT_BANNER_POSITION]], "the logo holds cel 23 at (15,159) " + str(banner))
	harness.step(BOOT_PAUSE_TICKS)
	var still_boot = harness.base_script() == BOOT_SCREEN
	harness.step()
	runner.assert_true(still_boot and harness.base_script() == PRESENTS_SCREEN and not harness.host.sound.is_playing(), "the presents screen follows 3000 ms after the hold and cuts the logo sound")
	harness.stop()

func _test_presents(runner: Node) -> void:
	var harness = _harness(runner)
	harness.module.show_title_presents()
	harness.play_ticks(2)
	var screen = harness.module.flow.base_screen()
	var stage = harness.module.stage
	var held_table = {
		screen.rabbit_leaves_door: [5, Vector2i(-42, 33)],
		screen.rabbit_turns: [5, Vector2i(-15, 2)],
		screen.rabbit_points: [0, Vector2i(0, 0)],
		screen.rabbit_runs_off: [24, Vector2i(207, 22)],
		screen.steam_logo: [17, Vector2i(6, -52)],
		screen.train_arrives: [9, Vector2i(-162, -48)],
		screen.train_face_turns: [3, Vector2i(0, -8)],
		screen.train_drives_off: [3, Vector2i(0, 22)],
		screen.train_face_holds: [5, Vector2i(0, -8)],
	}
	var positions = {screen.rabbit_leaves_door: Vector2i(320, 241), screen.steam_logo: Vector2i(1, 76), screen.train_arrives: Vector2i(1, 160)}
	var on_stage = stage.active_actors()
	runner.assert_true(harness.host.sound.current_key() == Rr2Assets.TITLE_OPENING_MUSIC and on_stage.size() == 3 and positions.keys().all(func(actor): return on_stage.has(actor) and actor.base_position == positions[actor]), "the presents screen plays 2000 with only the Rabbit, logo, and train on stage")
	var lines = harness.module.copyright_lines()
	var labels = screen.copyright_labels
	var font = harness.pack.font(Rr2Assets.TITLE_COPYRIGHT_FONT)
	var colors = harness.pack.palette_bytes(Rr2Assets.TITLE_PRESENTS_PALETTE)
	var sums = range(256).map(func(index): return colors[index * 3] + colors[index * 3 + 1] + colors[index * 3 + 2])
	runner.assert_true(labels.size() == 2 and labels[0].text == lines[0] and labels[1].text == lines[1] and lines[0] != "" and labels[0].anchor_point == Vector2i(5, 365) and labels[1].anchor_point == Vector2i(5, 365 + font.line_height()), "both copyright lines are placed at x 5")
	runner.assert_true(labels.size() == 2 and sums[labels[0].ink] == sums.min() and labels[1].ink == labels[0].ink and labels[0].get_parent() == stage.background, "the copyright lines use the darkest ink and sit under the actors")
	var holding = {}
	var last_held = {}
	var shown_sheets = {}
	for actor in held_table:
		actor.held.connect(func(): holding[actor] = true)
	var changed_ticks = []
	var previous = _offsets(screen.steam_logo)
	for ii in SCREEN_TICK_LIMIT:
		if harness.base_script() != PRESENTS_SCREEN:
			break
		for actor in stage.active_actors():
			shown_sheets[actor.sheet.key] = true
		harness.play_ticks()
		if harness.base_script() == PRESENTS_SCREEN:
			for actor in holding:
				if not last_held.has(actor):
					last_held[actor] = _offsets(actor)
		if harness.base_script() == PRESENTS_SCREEN and screen.steam_logo.state == TlcActor.ActorState.PLAYING:
			var current = _offsets(screen.steam_logo)
			if current != previous:
				changed_ticks.append(ii)
				previous = current
	var gaps = range(1, changed_ticks.size()).map(func(index): return changed_ticks[index] - changed_ticks[index - 1])
	runner.assert_true(not gaps.is_empty() and gaps.min() == 2 and gaps.all(func(gap): return gap % 2 == 0), "presents actors advance once every 2 ticks " + str(gaps))
	var expected = [Rr2Assets.TITLE_OPENING_MUSIC] + Rr2Assets.TITLE_PRESENTS_SPEECH + [Rr2Assets.TITLE_CLOSING_SOUND]
	runner.assert_true(harness.base_script() == STATION_SCREEN and harness.started.slice(0, expected.size()) == expected, "the presents sounds play in order and the station follows " + str(harness.started))
	runner.assert_true(not shown_sheets.has(Rr2Assets.TITLE_STEAM_PUFFS) and not shown_sheets.has(Rr2Assets.DEMO_PLAY_GAME_BUTTON) and shown_sheets.size() == 10, "the steam puffs and PLAY GAME button never appear " + str(shown_sheets.keys()))
	var held_results = held_table.values()
	var seen = held_table.keys().map(func(actor): return last_held.get(actor, []))
	var matches = range(seen.size()).all(func(index): return seen[index] == [held_results[index]])
	runner.assert_true(matches, "each scripted actor holds its cel and offset " + str(seen))
	harness.stop()

func _test_station(runner: Node) -> void:
	var harness = _harness(runner)
	harness.module.show_title_station()
	harness.step(2)
	var rabbit: TlcActor = harness.module.flow.base_screen().rabbit
	runner.assert_true(harness.module.stage.palette_key == Rr2Assets.TITLE_STATION_PALETTE and harness.host.sound.current_key() == Rr2Assets.TITLE_STATION_SPEECH and rabbit.base_position == Vector2i(0, 220), "the station plays 550 with the Rabbit at (0,220)")
	var ticks_to_hold = harness.step_until(func(): return rabbit.state == TlcActor.ActorState.HELD, SCREEN_TICK_LIMIT)
	runner.assert_true(ticks_to_hold > 0 and _offsets(rabbit) == [STATION_HELD], "the station Rabbit holds cel 29 " + str(_offsets(rabbit)))
	harness.step(STATION_PAUSE_TICKS + 5)
	runner.assert_true(harness.base_script() == STATION_SCREEN, "the station waits for its speech")
	harness.host.sound.notify_playback_finished()
	harness.step(3)
	runner.assert_true(harness.base_script() == SIGN_IN_SCREEN, "Sign-In follows the speech")
	harness.stop()
	var quick = _harness(runner)
	quick.module.show_title_station()
	quick.step(2)
	rabbit = quick.module.flow.base_screen().rabbit
	quick.step_until(func(): return rabbit.state == TlcActor.ActorState.HELD, SCREEN_TICK_LIMIT)
	quick.host.sound.notify_playback_finished()
	quick.step(STATION_PAUSE_TICKS)
	var still_station = quick.base_script() == STATION_SCREEN
	quick.step(3)
	runner.assert_true(still_station and quick.base_script() == SIGN_IN_SCREEN, "Sign-In waits 500 ms after the Rabbit holds")
	quick.stop()

func _show(harness: Harness, screen_script: String) -> void:
	if screen_script == PRESENTS_SCREEN:
		harness.module.show_title_presents()
	elif screen_script == STATION_SCREEN:
		harness.module.show_title_station()
	harness.step(2)

func _test_skips(runner: Node) -> void:
	var order = [BOOT_SCREEN, PRESENTS_SCREEN, STATION_SCREEN, SIGN_IN_SCREEN]
	for input in [null, KEY_ENTER, KEY_SPACE, KEY_Q, KEY_7, KEY_LEFT, KEY_F1]:
		var harness = _harness(runner)
		var results = []
		for screen_index in 3:
			harness.step(2)
			var previous_sound = harness.host.sound.current_key()
			for ii in 2:
				if input == null:
					harness.click(CLICK_POINT)
				else:
					harness.press(input)
			harness.step()
			results.append(previous_sound != "" and harness.base_script() == order[screen_index + 1] and harness.host.sound.current_key() != previous_sound)
		runner.assert_true(results == [true, true, true], ("a click" if input == null else OS.get_keycode_string(input)) + " moves one screen forward from each title screen and stops the sound " + str(results))
		harness.stop()

func _test_quit(runner: Node) -> void:
	for screen_script in [BOOT_SCREEN, PRESENTS_SCREEN, STATION_SCREEN]:
		var harness = _harness(runner)
		_show(harness, screen_script)
		harness.press(KEY_ESCAPE)
		harness.step()
		runner.assert_true(harness.exit_count == 1 and harness.module.flow.overlays().is_empty() and harness.base_script() == screen_script, "Escape leaves the game at once from " + screen_script.get_file())
		harness.stop()
		harness = _harness(runner)
		_show(harness, screen_script)
		harness.press(KEY_ESCAPE)
		harness.press(KEY_SPACE)
		harness.step()
		runner.assert_true(harness.exit_count == 1 and harness.base_script() == screen_script, "a skip right after Escape does not cancel leaving " + screen_script.get_file())
		harness.stop()
