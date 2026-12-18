extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const RrkExitRoutes = preload("res://testing/suites/rrk_exit_routes.gd")

const SAVE_DIRECTORY = "user://test_rrk_intro/"
const PACK_PATH = "res://retail/rrk.tlczip"
const PLACEHOLDER_SCRIPT = "res://game/rrk/screen/rrk_placeholder_screen.gd"
const CHANGE_TICKS = 3
const STAGE_LIMIT = 4000
const STEP_MILLISECONDS = 100
const MOVIE_FRAMES = 68
const LOGO_SHEET = RrkAssets.INTRO_LOGO
const LOGO_BACKGROUND = RrkAssets.INTRO_LOGO_BACKGROUND
const LAYOUT = {
	3: [RrkAssets.INTRO_STORY_BACKGROUNDS[0], [RrkAssets.INTRO_MATTIE_CLIPS[0], RrkAssets.INTRO_PHONE_CLIPS[0]]],
	4: [RrkAssets.INTRO_SPLIT_BACKGROUND, [RrkAssets.INTRO_PHONE_CLIPS[1], RrkAssets.INTRO_CHARLIE_CLIPS[1], RrkAssets.INTRO_MATTIE_CLIPS[1]]],
	5: [RrkAssets.INTRO_STORY_BACKGROUNDS[1], [RrkAssets.INTRO_MATTIE_CLIPS[2], RrkAssets.INTRO_PHONE_CLIPS[2], RrkAssets.INTRO_PONY_CLIPS[0]]],
	6: [RrkAssets.INTRO_STORY_BACKGROUNDS[4], [RrkAssets.INTRO_PONY_CLIPS[1]]],
	7: [RrkAssets.INTRO_STORY_BACKGROUNDS[3], [RrkAssets.INTRO_MATTIE_CLIPS[3], RrkAssets.INTRO_PONY_CLIPS[2], RrkAssets.INTRO_CHARLIE_CLIPS[0]]],
	9: [RrkAssets.INTRO_STORY_BACKGROUNDS[3], [RrkAssets.INTRO_MATTIE_CLIPS[4], RrkAssets.INTRO_CHARLIE_CLIPS[2]]],
	10: [RrkAssets.INTRO_TOUR_BACKGROUNDS[1], [RrkAssets.INTRO_CHARLIE_CLIPS[3], RrkAssets.INTRO_MATTIE_CLIPS[5], RrkAssets.INTRO_LITTLE_POP, RrkAssets.INTRO_SPEAKER, RrkAssets.INTRO_JUKEBOX, RrkAssets.INTRO_SIGNS[0], RrkAssets.INTRO_SIGNS[1], RrkAssets.INTRO_SIGNS[2], RrkAssets.INTRO_SIGNS[3], RrkAssets.INTRO_SIGNS[4]]],
	11: [RrkAssets.INTRO_TOUR_BACKGROUNDS[0], [RrkAssets.INTRO_LIST_ENTRIES[0], RrkAssets.INTRO_LIST_ENTRIES[1], RrkAssets.INTRO_LIST_ENTRIES[2], RrkAssets.INTRO_LIST_ENTRIES[3], RrkAssets.INTRO_LIST_ENTRIES[4], RrkAssets.INTRO_SPECS[0], RrkAssets.INTRO_SPECS[1], RrkAssets.INTRO_SPECS[2], RrkAssets.INTRO_SPECS[3], RrkAssets.INTRO_SPECS[4], RrkAssets.INTRO_LABELS[0], RrkAssets.INTRO_LABELS[1], RrkAssets.INTRO_LABELS[2], RrkAssets.INTRO_LABELS[3], RrkAssets.INTRO_LABELS[4], RrkAssets.INTRO_DUMMY]],
	12: [RrkAssets.INTRO_TOUR_BACKGROUNDS[1], [RrkAssets.INTRO_CHARLIE_CLIPS[4], RrkAssets.INTRO_MATTIE_CLIPS[6], RrkAssets.INTRO_LITTLE_POP, RrkAssets.INTRO_SPEAKER, RrkAssets.INTRO_LIST, RrkAssets.INTRO_JUKEBOX, RrkAssets.INTRO_SIGNS[0], RrkAssets.INTRO_SIGNS[1], RrkAssets.INTRO_SIGNS[2], RrkAssets.INTRO_SIGNS[3], RrkAssets.INTRO_SIGNS[4]]],
}

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: RrkModule

	func _module() -> TlcShellModule:
		return module

	func intro() -> RrkIntroScreen:
		var screen = module.flow.base_screen()
		return screen if screen is RrkIntroScreen else null

	func sheets() -> Array:
		var found: Array = []
		for player in intro().players:
			found.append(player.get_meta("sheet"))
		found.sort()
		return found

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	_test_start(runner)
	_test_stage_two(runner)
	_test_skip(runner)
	_test_layout(runner)
	_test_clicks(runner)
	_test_hand_offs(runner)
	_test_natural_run(runner)
	_test_exit_routes(runner)

func _open(runner: Node, start_stage: int = 0) -> Harness:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var harness = Harness.new()
	harness.attach(runner, "rrk", ShellTestSupport.SharedPacks.open_path(PACK_PATH), SAVE_DIRECTORY)
	harness.module = RrkModule.new()
	harness.start_module()
	if start_stage > 0:
		harness.module.show_intro(start_stage)
		harness.step(CHANGE_TICKS)
	return harness

func _close(harness: Harness) -> void:
	harness.stop()
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)

func _test_start(runner: Node) -> void:
	var harness = _open(runner)
	var intro = harness.intro()
	runner.assert_true(intro != null and intro.current_stage == 1 and intro.skip_allowed, "the intro starts at stage 1 with the skip flag set")
	runner.assert_true(harness.module.stage.background_key == LOGO_BACKGROUND and harness.sheets() == [LOGO_SHEET], "stage 1 shows the logo backdrop and the logo sheet")
	var logo = intro.players[0]
	runner.assert_true(logo.sequence_name == "Logo" and logo.playing, "stage 1 plays the Logo sequence")
	_close(harness)
	harness = _open(runner, 9)
	runner.assert_true(harness.intro().current_stage == 9 and not harness.intro().skip_allowed, "starting at stage 9 clears the skip flag")
	_close(harness)

func _test_stage_two(runner: Node) -> void:
	var harness = _open(runner)
	var intro = harness.intro()
	var frames = int(harness.pack.manifest().get("movie", {}).get("frames", 0))
	runner.assert_true(frames == MOVIE_FRAMES and harness.pack.has_entry(RrkAssets.INTRO_MOVIE_ENTRY), "the pack holds the 68 frame intro movie")
	intro.begin_stage(RrkIntroStages.MOVIE_STAGE)
	runner.assert_true(intro.current_stage == 2 and intro.movie_active and intro.players.is_empty() and harness.module.stage.background_key == RrkAssets.INTRO_STORY_BACKGROUNDS[2], "stage 2 shows the opening backdrop and starts the movie")
	harness.click(Vector2(320, 240))
	harness.step(CHANGE_TICKS)
	runner.assert_true(intro.current_stage == 2 and intro.movie_active, "a click does nothing to the movie")
	harness.host.movie_player.finished.emit()
	runner.assert_true(intro.current_stage == 3 and not intro.movie_active, "the end of the movie starts stage 3")
	_close(harness)

func _test_skip(runner: Node) -> void:
	for stage_number in range(1, 9):
		var harness = _open(runner)
		var intro = harness.intro()
		if stage_number > 1:
			intro.begin_stage(stage_number)
		harness.press(KEY_SPACE)
		harness.step(CHANGE_TICKS)
		runner.assert_true(_is_sign_in(harness), "Space at stage " + str(stage_number) + " routes to sign_in")
		_close(harness)
	for stage_number in range(9, 13):
		var harness = _open(runner, stage_number)
		var before = harness.intro()
		harness.press(KEY_SPACE)
		harness.press(KEY_ESCAPE)
		harness.step(CHANGE_TICKS)
		runner.assert_true(harness.intro() == before and before.current_stage == stage_number, "Space and Escape at stage " + str(stage_number) + " do nothing")
		_close(harness)

func _is_sign_in(harness: Harness) -> bool:
	var screen = harness.module.flow.base_screen()
	return screen is RrkSignInScreen and harness.module.current_route.name == "sign_in"

func _test_layout(runner: Node) -> void:
	for stage_number in LAYOUT:
		var harness = _open(runner, RrkIntroStages.FIRST_TOUR_STAGE if stage_number >= 9 else 0)
		var intro = harness.intro()
		intro.begin_stage(stage_number)
		var expected: Array = LAYOUT[stage_number][1].duplicate()
		expected.sort()
		runner.assert_true(harness.module.stage.background_key == LAYOUT[stage_number][0] and harness.module.stage.palette_key == LAYOUT[stage_number][0], "stage " + str(stage_number) + " shows its backdrop and palette")
		runner.assert_true(harness.sheets() == expected, "stage " + str(stage_number) + " builds exactly its actors")
		_close(harness)
	var harness = _open(runner, RrkIntroStages.LIST_STAGE)
	var layers: Array = []
	for player in harness.intro().players:
		if player.z_index != 0:
			layers.append(player.z_index)
	runner.assert_true(layers == [-5, -6, -7, -8, -9], "stage 11 puts the five list panels on layers -5 to -9")
	_close(harness)
	harness = _open(runner)
	harness.intro().begin_stage(3)
	var lit_shown = false
	for ii in 80:
		harness.intro().advance_animation(125)
		if harness.module.stage.background_key == RrkAssets.INTRO_STORY_BACKGROUNDS[1]:
			lit_shown = true
			break
	runner.assert_true(lit_shown, "stage 3 swaps to the lit room backdrop during Mat01")
	_close(harness)

func _test_clicks(runner: Node) -> void:
	var harness = _open(runner, RrkIntroStages.LIST_STAGE)
	harness.click(Vector2(320, 240))
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.intro().current_stage == 12, "a click at stage 11 moves to stage 12")
	harness.click(Vector2(320, 240))
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.intro().current_stage == 12, "a click at stage 12 only skips the current clip")
	_close(harness)
	harness = _open(runner)
	harness.intro().begin_stage(7)
	harness.step(CHANGE_TICKS)
	harness.click(Vector2(320, 240))
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.intro().current_stage == 7 and harness.host.sound_pool.is_idle(), "a click at stage 7 stops the speech and keeps the stage")
	_close(harness)

func _test_hand_offs(runner: Node) -> void:
	var harness = _open(runner)
	harness.intro().begin_stage(RrkIntroStages.HAND_OFF_STAGE)
	harness.step(CHANGE_TICKS)
	runner.assert_true(_is_sign_in(harness), "stage 8 routes to sign_in")
	_close(harness)
	harness = _open(runner, RrkIntroStages.FIRST_TOUR_STAGE)
	harness.intro().begin_stage(RrkIntroStages.CAMPSITE_STAGE)
	harness.step(CHANGE_TICKS)
	var screen = harness.module.flow.base_screen()
	runner.assert_true(screen is RrkCampsiteScreen and screen.mode == 0 and harness.module.current_route.name == "campsite", "stage 13 routes to campsite mode 0")
	_close(harness)

func _record_stage(seen: Array, intro: RrkIntroScreen) -> void:
	if seen.is_empty() or seen[-1] != intro.current_stage:
		seen.append(intro.current_stage)

func _test_natural_run(runner: Node) -> void:
	var harness = _open(runner)
	var before = harness.module.session.snapshot.duplicate(true)
	var intro = harness.intro()
	var seen: Array = []
	var guard = 0
	while guard < STAGE_LIMIT and is_instance_valid(intro) and harness.intro() == intro and intro.current_stage < RrkIntroStages.HAND_OFF_STAGE:
		guard += 1
		if intro.current_stage == RrkIntroStages.MOVIE_STAGE:
			harness.host.movie_player.finished.emit()
		intro.advance_animation(STEP_MILLISECONDS)
		_record_stage(seen, intro)
		harness.step(1)
		harness.host.sound_pool.stop_all()
		if is_instance_valid(intro):
			_record_stage(seen, intro)
	harness.step(CHANGE_TICKS)
	runner.assert_true(seen == [1, 2, 3, 4, 5, 6, 7, 8] and _is_sign_in(harness), "the intro runs stages 1 to 8 in order and ends at sign_in")
	runner.assert_true(harness.module.session.snapshot == before, "the intro writes no save data")
	var never_loaded = true
	for stage_number in range(1, 14):
		for entry in RrkIntroStages.actors(stage_number):
			never_loaded = never_loaded and entry.sheet != RrkAssets.INTRO_UNUSED_CLIP
	runner.assert_true(never_loaded and RrkAssets.INTRO_MUSIC.begins_with(RrkAssets.LIBRARY_INTRO) and not _tables_play_music(harness.pack), "the opening music is never played")
	_close(harness)

func _tables_play_music(pack: TlcPack) -> bool:
	for stage_number in range(1, 14):
		for entry in RrkIntroStages.actors(stage_number):
			var description = JSON.parse_string(pack.read_entry(TlcPack.resource_entry(TlcPack.KIND_SHEETS, entry.sheet, ".json")).get_string_from_utf8())
			for sequence in description.sequences:
				for event in sequence.events:
					if event.get("sound", "") == RrkAssets.INTRO_MUSIC:
						return true
	return false

func _test_exit_routes(runner: Node) -> void:
	for route in RrkExitRoutes.all_routes():
		var harness = _open(runner)
		var routes = RrkExitRoutes.new()
		var portal_host = Node.new()
		portal_host.set_meta("unused", true)
		portal_host.set_script(preload("res://testing/suites/rrk_exit_route_host.gd"))
		portal_host.module = harness.module
		portal_host.game_host = harness.host
		runner.assert_true(routes.leave(portal_host, route), "exit route " + route + " leaves the game")
		portal_host.free()
		_close(harness)
