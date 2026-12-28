extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const ErrorCounter = preload("res://testing/suites/error_counter.gd")
const PACK_PATH = "res://retail/rr3.tlczip"
const SAVE_DIRECTORY = "user://test_rr3_shell/"
const OPENING_SCREEN = "res://game/rr3/screen/rr3_opening_screen.gd"
const TITLE_SCREEN = "res://game/rr3/screen/rr3_title_screen.gd"
const SIGN_IN_SCREEN = "res://game/rr3/screen/rr3_sign_in_screen.gd"
const TICK_LIMIT = 1500
const PROMPT_TICKS = 300
const DISSOLVE_TICKS = 3
const CLICK_POINT = Vector2(256, 192)

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: Rr3Module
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

	func segment() -> int:
		var screen = module.flow.base_screen()
		return screen.segment if screen is Rr3OpeningScreen else -1

	func shows(palette_key: String, background_key: String) -> bool:
		return module.stage.palette_key == palette_key and module.stage.background_key == background_key

	func music_key() -> String:
		return host.use_music_player().current_key()

	func _module() -> TlcShellModule:
		return module

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	var counter = ErrorCounter.new()
	OS.add_logger(counter)
	_test_sound_format(runner)
	_test_natural_order(runner)
	_test_titles(runner)
	_test_keys(runner)
	_test_quit(runner)
	await runner.get_tree().process_frame
	OS.remove_logger(counter)
	var errors = counter.messages.filter(func(message): return not message.begins_with("FAIL: "))
	runner.assert_true(errors.is_empty(), "the RR3 opening logs no errors " + str(errors))

func _harness(runner: Node) -> Harness:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var harness = Harness.new()
	harness.attach(runner, "rr3", ShellTestSupport.SharedPacks.open_path(PACK_PATH), SAVE_DIRECTORY)
	harness.module = Rr3Module.new()
	harness.start_module()
	harness.finishes_sounds = false
	return harness

func _jump(harness: Harness, segment: Rr3Assets.OpeningSegment) -> void:
	harness.module.show_opening(segment, false)
	harness.step()

func _test_sound_format(runner: Node) -> void:
	var harness = _harness(runner)
	var channel = harness.host.sound
	channel.stop()
	var clip = AudioStreamWAV.new()
	clip.mix_rate = 11025
	var samples = PackedByteArray()
	samples.resize(1000)
	clip.data = samples
	channel.play_stream("short_low_rate", clip, 1)
	runner.assert_true(channel.is_playing_key("short_low_rate") and channel.player.stream.mix_rate == 11025, "RR3 plays a short clip, at its own rate")
	harness.stop()

func _test_natural_order(runner: Node) -> void:
	var harness = _harness(runner)
	runner.assert_true(harness.segment() == Rr3Assets.OpeningSegment.LOGO and harness.shows(Rr3Assets.OPENING_LOGO_PALETTE, Rr3Assets.OPENING_LOGO_BACKGROUND) and harness.music_key() == Rr3Assets.OPENING_LOGO_MUSIC, "RR3 starts on the logo with its music")
	var logo_screen = harness.module.flow.base_screen()
	var ticks = harness.step_until(func(): return logo_screen.animation_done, TICK_LIMIT)
	runner.assert_true(ticks > 0 and not harness.module.stage.stamped_cels().is_empty(), "the logo builds up from stamped cels")
	harness.step(20)
	runner.assert_true(harness.segment() == Rr3Assets.OpeningSegment.LOGO, "the logo waits for its music")
	harness.host.use_music_player().stop()
	harness.step(2)
	runner.assert_true(harness.segment() == Rr3Assets.OpeningSegment.LOGO and harness.module.dissolve.covering, "the dissolve covers the logo before the next screen")
	harness.step(DISSOLVE_TICKS)
	runner.assert_true(harness.segment() == Rr3Assets.OpeningSegment.SECOND and harness.shows(Rr3Assets.OPENING_SECOND_PALETTE, Rr3Assets.OPENING_SECOND_BACKGROUND) and harness.music_key() == Rr3Assets.OPENING_SECOND_MUSIC and harness.host.sound.current_key() == Rr3Assets.OPENING_SECOND_SOUND, "the second screen starts the song and the voice")
	harness.step(DISSOLVE_TICKS)
	runner.assert_true(harness.module.dissolve.covered_tile_count() == 0, "the dissolve uncovers the new screen")
	harness.host.sound.notify_playback_finished()
	harness.step(2 + DISSOLVE_TICKS)
	runner.assert_true(harness.segment() == Rr3Assets.OpeningSegment.TITLES and harness.shows(Rr3Assets.OPENING_TITLE_PALETTE, Rr3Assets.OPENING_TITLE_BACKGROUND) and harness.music_key() == Rr3Assets.OPENING_SECOND_MUSIC and harness.host.use_music_player().is_looping(), "the titles follow and the song keeps playing")
	for ii in TICK_LIMIT:
		if harness.segment() != Rr3Assets.OpeningSegment.TITLES:
			break
		harness.play_ticks()
	runner.assert_true(harness.segment() == Rr3Assets.OpeningSegment.CONTINUE and harness.shows(Rr3Assets.OPENING_CONTINUE_PALETTE, Rr3Assets.OPENING_CONTINUE_BACKGROUND), "the continue screen follows the titles")
	var screen = harness.module.flow.base_screen()
	harness.started.clear()
	for ii in TICK_LIMIT:
		if screen.prompt != null:
			break
		harness.play_ticks()
	var effects = harness.started.filter(func(key): return key.begins_with(Rr3Assets.SOUND_EFFECT_CONTAINER + ":"))
	runner.assert_true(screen.prompt != null and screen.prompt.text != "" and screen.prompt.anchor_point.x == 256 and not effects.is_empty(), "the animation plays its effects and then shows the prompt " + str(harness.started))
	harness.step(PROMPT_TICKS - 1)
	var waiting = harness.segment() == Rr3Assets.OpeningSegment.CONTINUE and not harness.module.dissolve.covering
	harness.step(3 + DISSOLVE_TICKS)
	runner.assert_true(waiting and harness.base_script() == SIGN_IN_SCREEN and harness.music_key() == Rr3Assets.MAIN_MENU_MUSIC, "the prompt leaves after 30 s for Sign-In and its song")
	harness.stop()

func _test_titles(runner: Node) -> void:
	var harness = _harness(runner)
	_jump(harness, Rr3Assets.OpeningSegment.TITLES)
	var screen = harness.module.flow.base_screen()
	var order: Array = []
	var cue_ticks: Array = []
	var highlight_after: Array = []
	var held_counts: Array = []
	var track_ticks = 0
	var track_index = -1
	for ii in TICK_LIMIT:
		if harness.segment() != Rr3Assets.OpeningSegment.TITLES:
			break
		var started_before = harness.started.size()
		var highlights_before = screen.highlights.size()
		harness.play_ticks()
		if harness.segment() != Rr3Assets.OpeningSegment.TITLES:
			break
		track_ticks += 1
		if screen.actor.track_index != track_index:
			track_index = screen.actor.track_index
			track_ticks = 0
			order.append(track_index)
		if harness.started.size() > started_before and Rr3Assets.OPENING_TITLE_CUE_SOUNDS.has(harness.started.back()):
			cue_ticks.append(track_ticks)
		if screen.highlights.size() > highlights_before:
			highlight_after.append(track_index)
			held_counts.append(screen.actor.drawn_cels.size())
	var narration = Rr3Assets.OPENING_TITLE_NARRATION_SOUNDS
	var cues = Rr3Assets.OPENING_TITLE_CUE_SOUNDS.slice(1)
	var expected = [narration[0], cues[0], narration[1], cues[1], narration[2], cues[2], narration[3], cues[3], narration[4]]
	runner.assert_true(order == [0, 1, 2, 3, 4, 5], "the six title tracks play in order " + str(order))
	runner.assert_true(harness.started.filter(func(key): return key != "") == expected, "cues and narration alternate " + str(harness.started))
	runner.assert_true(cue_ticks.size() == 4 and range(4).all(func(index): return absi(cue_ticks[index] - Rr3Assets.OPENING_TITLE_CUE_TICKS[index + 1]) <= 1), "cues start at ticks 5, 10, 10, 10 " + str(cue_ticks))
	runner.assert_true(highlight_after == [1, 2, 3, 4] and held_counts.all(func(count): return count > 0), "a highlight follows tracks 1 to 4 over the held frame " + str(highlight_after))
	harness.stop()

func _press(harness: Harness, input: Variant) -> void:
	if input == null:
		harness.click(CLICK_POINT)
	else:
		harness.press(input)
	harness.step()

func _test_keys(runner: Node) -> void:
	for input in [null, KEY_ENTER]:
		var harness = _harness(runner)
		var seen: Array = []
		for ii in 4:
			harness.step(2)
			_press(harness, input)
			seen.append(harness.segment())
		var label = "a tap" if input == null else "Enter"
		runner.assert_true(seen == [1, 2, 3, -1] and harness.base_script() == SIGN_IN_SCREEN and harness.music_key() == Rr3Assets.MAIN_MENU_MUSIC, label + " advances one segment each time " + str(seen))
		harness.stop()
	for segment in [Rr3Assets.OpeningSegment.LOGO, Rr3Assets.OpeningSegment.CONTINUE]:
		var harness = _harness(runner)
		_jump(harness, segment)
		_press(harness, KEY_SPACE)
		runner.assert_true(harness.base_script() == SIGN_IN_SCREEN and harness.host.sound.current_key() == Rr3Assets.SIGN_IN_PROMPT_SOUND, "Space reaches Sign-In from segment " + str(segment))
		harness.stop()
	for input in [null, KEY_Q]:
		var harness = _harness(runner)
		var screen = harness.module.flow.base_screen()
		harness.step_until(func(): return screen.animation_done, TICK_LIMIT)
		_press(harness, input)
		runner.assert_true(harness.segment() == Rr3Assets.OpeningSegment.SECOND and harness.exit_count == 0, "any input after the logo animation goes to segment 2 " + str(input))
		harness.stop()
	var ignored = _harness(runner)
	_press(ignored, KEY_Q)
	runner.assert_true(ignored.segment() == Rr3Assets.OpeningSegment.LOGO, "other keys do nothing while the logo animates")
	ignored.stop()

func _test_quit(runner: Node) -> void:
	for segment in [Rr3Assets.OpeningSegment.LOGO, Rr3Assets.OpeningSegment.CONTINUE]:
		var harness = _harness(runner)
		_jump(harness, segment)
		_press(harness, KEY_ESCAPE)
		runner.assert_true(harness.exit_count == 1, "Escape quits without a question from segment " + str(segment))
		harness.stop()
		var asked = _harness(runner)
		_jump(asked, segment)
		var handled = asked.module.handle_back()
		asked.step()
		runner.assert_true(handled and asked.module.flow.overlays().size() == 1 and asked.exit_count == 0, "back asks from segment " + str(segment))
		asked.stop()
	var harness = _harness(runner)
	_jump(harness, Rr3Assets.OpeningSegment.SECOND)
	_press(harness, KEY_ESCAPE)
	var dialog = harness.module.flow.top_screen()
	runner.assert_true(dialog is TlcFormDialog and dialog.message_block != null and not harness.module.handle_back(), "Escape asks on segment 2")
	harness.host.sound.notify_playback_finished()
	harness.step(10)
	runner.assert_true(harness.segment() == Rr3Assets.OpeningSegment.SECOND and not harness.module.dissolve.covering, "the opening holds behind the question")
	_press(harness, KEY_ESCAPE)
	harness.step(2 + DISSOLVE_TICKS)
	runner.assert_true(harness.segment() == Rr3Assets.OpeningSegment.TITLES and harness.exit_count == 0, "No continues the opening")
	harness.stop()
	var leaving = _harness(runner)
	_jump(leaving, Rr3Assets.OpeningSegment.SECOND)
	_press(leaving, KEY_ESCAPE)
	_press(leaving, KEY_ENTER)
	runner.assert_true(leaving.exit_count == 1, "Yes quits")
	leaving.stop()
