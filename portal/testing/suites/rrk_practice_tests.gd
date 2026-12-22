extends RefCounted

const NumberLumberRoutes = preload("res://testing/suites/rrk_exit_route_number_lumber.gd")
const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")

const SAVE_DIRECTORY = "user://test_rrk_practice/"
const PACK_PATH = "res://retail/rrk.tlczip"
const CHANGE_TICKS = 3
const NAMES = ["Amy", "Bob"]
const OUTSIDE_POINT = Vector2(10, 10)
const EXPECTED_POSITIONS = [Vector2i(86, 14), Vector2i(497, 21), Vector2i(269, 134), Vector2i(78, 262), Vector2i(411, 299)]
const EXPECTED_SITES = [5, 4, 1, 2, 3]

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: RrkModule

	func _module() -> TlcShellModule:
		return module

	func screen() -> RrkPracticeScreen:
		return module.flow.base_screen() as RrkPracticeScreen

	func press_spot(spot_name: String) -> void:
		click(Vector2(screen().hotspots.spot_rect(spot_name).get_center()))
		step(CHANGE_TICKS)

	func hover_spot(spot_name: String) -> void:
		var event = InputEventMouseMotion.new()
		event.position = Vector2(screen().hotspots.spot_rect(spot_name).get_center())
		module.flow.handle_input(event)

	func type(text: String) -> void:
		for ii in text.length():
			var event = EngineTestSupport.key_press(text.substr(ii, 1).to_upper().unicode_at(0) as Key)
			event.unicode = text.unicode_at(ii)
			module.flow.handle_input(event)

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	_test_layout(runner)
	_test_sites(runner)
	_test_sounds(runner)
	_test_sign_in(runner)
	_test_entry(runner)
	_test_return_and_writes(runner)
	_test_exit_routes(runner)

func _open(runner: Node, names: Array = NAMES, complete: bool = false) -> Harness:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var harness = Harness.new()
	harness.attach(runner, "rrk", ShellTestSupport.SharedPacks.open_path(PACK_PATH), SAVE_DIRECTORY)
	harness.module = RrkModule.new()
	harness.start_module()
	for player_name in names:
		harness.module.session.create_profile(player_name)
	if not names.is_empty():
		harness.module.session.set_active_profile(names[0])
	if complete:
		for path in range(1, RrkAssets.PATH_COUNT + 1):
			harness.module.session.set_counter(path, RrkProgress.SUPPLY_MAX)
			harness.module.session.award_bonus(path)
	harness.module.session.practice = true
	harness.module.replace_screen("practice", 0)
	harness.step(CHANGE_TICKS)
	return harness

func _close(harness: Harness) -> void:
	harness.stop()
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)

func _test_layout(runner: Node) -> void:
	var harness = _open(runner)
	var screen = harness.screen()
	runner.assert_true(screen != null and harness.module.stage.background_key == RrkAssets.PRACTICE_BACKGROUND and harness.module.stage.palette_key == RrkAssets.PRACTICE_PALETTE, "practice shows its backdrop and palette")
	var positions_ok = true
	for ii in 5:
		positions_ok = positions_ok and screen.hotspots.spot_rect(RrkPracticeScreen.spot_for(ii)).position == EXPECTED_POSITIONS[ii]
	runner.assert_true(positions_ok and RrkAssets.PRACTICE_BUTTON_SITES == EXPECTED_SITES, "the five site buttons sit at their positions and map to paths 5, 4, 1, 2, 3")
	runner.assert_true(screen.hotspots.spot_rect("sign_in").position == Vector2i(3, 391) and screen.signs.size() == 5, "the Sign-In button and five signs are placed")
	_close(harness)

func _test_sites(runner: Node) -> void:
	for ii in 5:
		var harness = _open(runner)
		harness.press_spot(RrkPracticeScreen.spot_for(ii))
		var route = harness.module.current_route
		runner.assert_true(route.name == "skill_site" and route.path == EXPECTED_SITES[ii] and harness.module.session.practice and not harness.module.session.pop_allowed, "button " + str(ii) + " opens path " + str(EXPECTED_SITES[ii]) + " in practice with POP off")
		_close(harness)
	var harness = _open(runner)
	harness.click(OUTSIDE_POINT)
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.current_route.name == "practice" and harness.module.session.pop_allowed, "a click on empty backdrop does nothing")
	_close(harness)

func _test_sounds(runner: Node) -> void:
	var harness = _open(runner)
	var screen = harness.screen()
	var pool = harness.host.sound_pool
	runner.assert_true(screen.prompt_handle >= 0 and pool.is_active(screen.prompt_handle), "the prompt clip plays at entry")
	harness.hover_spot(RrkPracticeScreen.spot_for(0))
	runner.assert_true(screen.played_clips == [RrkAssets.PRACTICE_SITE_SOUNDS[4]], "hovering button 0 plays the path 5 clip")
	harness.hover_spot("sign_in")
	harness.hover_spot(RrkPracticeScreen.spot_for(0))
	runner.assert_true(screen.played_clips == [RrkAssets.PRACTICE_SITE_SOUNDS[4], RrkAssets.PRACTICE_SITE_SOUNDS[4]], "a second hover replays the same clip")
	harness.hover_spot(RrkPracticeScreen.spot_for(4))
	runner.assert_true(screen.played_clips.back() == RrkAssets.PRACTICE_SITE_SOUNDS[2], "hovering button 4 plays the path 3 clip")
	_close(harness)

func _test_sign_in(runner: Node) -> void:
	var harness = _open(runner)
	harness.press_spot("sign_in")
	runner.assert_true(harness.module.current_route.name == "sign_in" and harness.module.flow.base_screen() is RrkSignInScreen and not harness.module.session.practice, "Sign-In returns to sign in and ends practice")
	_close(harness)
	harness = _open(runner)
	harness.press(KEY_ESCAPE)
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.current_route.name == "sign_in", "Escape returns to sign in")
	_close(harness)
	harness = _open(runner)
	harness.module.handle_back()
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.current_route.name == "sign_in", "Android back returns to sign in")
	_close(harness)

func _test_entry(runner: Node) -> void:
	var harness = _open(runner, [])
	harness.module.replace_screen("sign_in", 0)
	harness.step(CHANGE_TICKS)
	var sign_in = harness.module.flow.base_screen()
	sign_in.start(true)
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.current_route.name == "sign_in" and harness.module.session.profile_count() == 0, "Practice with an empty entry does nothing")
	harness.type("kim")
	sign_in.start(true)
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.session.has_profile("Kim") and harness.module.flow.base_screen() is RrkPracticeScreen and harness.module.session.practice, "Practice with a new name adds it, skips the intro, and opens practice")
	_close(harness)
	harness = _open(runner)
	harness.module.replace_screen("sign_in", 0)
	harness.step(CHANGE_TICKS)
	harness.module.flow.base_screen().start(true)
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.session.active_profile == "Amy" and harness.module.flow.base_screen() is RrkPracticeScreen, "Practice with an existing name loads it and opens practice")
	_close(harness)
	harness = _open(runner, NAMES, true)
	harness.module.replace_screen("sign_in", 0)
	harness.step(CHANGE_TICKS)
	harness.module.flow.base_screen().start(true)
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.flow.base_screen() is RrkPracticeScreen and harness.module.flow.overlays().is_empty(), "Practice for a complete game never shows the replay box")
	_close(harness)

func _test_return_and_writes(runner: Node) -> void:
	var harness = _open(runner)
	var session = harness.module.session
	session.set_practice_level(3, 4)
	var before = session.record().duplicate(true)
	harness.press_spot(RrkPracticeScreen.spot_for(4))
	harness.step(CHANGE_TICKS)
	var site = harness.module.flow.base_screen() as RrkNumberLumberScreen
	runner.assert_true(site != null and NumberLumberRoutes.play(site, harness.host.sound_pool, func(): return not site.locked), "the practice site opens and unlocks")
	harness.module.handle_back()
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.flow.base_screen() is RrkPracticeScreen and session.practice and session.practice_level(3) == 4, "returning from a site rebuilds practice and keeps the practice level")
	var after = session.record()
	var untouched = true
	for key in ["counters", "bonus_flags", "story_id", "factoid_id", "intro_flags", "scene_e_flags"]:
		if before.has(key) and before[key] != after.get(key):
			untouched = false
	runner.assert_true(untouched and session.total_collected() == 0, "practice writes nothing to supplies, bonus flags, or story positions")
	_close(harness)

func _test_exit_routes(runner: Node) -> void:
	for route in ["practice_leave", "practice_site"]:
		var harness = _open(runner)
		var routes = preload("res://testing/suites/rrk_exit_routes.gd").new()
		var portal_host = Node.new()
		portal_host.set_script(preload("res://testing/suites/rrk_exit_route_host.gd"))
		portal_host.module = harness.module
		portal_host.game_host = harness.host
		runner.assert_true(routes.leave(portal_host, route), "exit route " + route + " leaves the game")
		portal_host.free()
		_close(harness)
