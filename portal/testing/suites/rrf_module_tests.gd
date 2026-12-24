extends RefCounted

const TestSupport = preload("res://testing/suites/test_support.gd")
const RETAIL_REGISTRY_PATH = "res://retail/registry.json"
const PACK_PATHS = ["res://retail/rrf.tlczip", "res://retail/rr1.tlczip"]
const BUILT_SCREENS = ["opening", "sign_in", "hub", "picture_spelling", "week_days", "treehouse", "store", "workshop", "animal_riddles", "animal_map", "board_measure", "missing_words", "word_blends", "word_problems", "coin_counter", "progress_clock", "progress_picture", "remove_name", "sign_in_notice", "yes_no", "options"]

func run(runner: Node) -> void:
	_test_timer(runner)
	_test_random_pick(runner)
	if not FileAccess.file_exists(RETAIL_REGISTRY_PATH) or not PACK_PATHS.all(func(path): return FileAccess.file_exists(path)):
		print("SKIP: the RRF and RR1 retail packs are needed for the RRF module tests")
		return
	Portal.Registry.load_registry(RETAIL_REGISTRY_PATH)
	await _check_game(runner, "rrf", Vector2i(640, 480))
	await _check_game(runner, "rr1", Vector2i(512, 384))
	TestSupport.use_fixture_registry()
	TestSupport.clear_scene()

func _check_game(runner: Node, game_id: String, expected_size: Vector2i) -> void:
	var host = await TestSupport.enter_game(runner, {"game_id": game_id})
	runner.assert_true(host != null, game_id + " starts in the game host")
	if host == null:
		return
	var module = host.module
	runner.assert_true(module.stage.native_size == expected_size, game_id + " runs on a " + str(expected_size) + " stage")
	runner.assert_true(host.game_host.stage.size == expected_size, game_id + " runs in a " + str(expected_size) + " viewport")
	if game_id == "rrf":
		runner.assert_true(module.flow.base_screen() is RrfOpeningScreen and RrfModule.launcher_art(host.game_host.pack) != null, "RRF starts at the opening and has launcher art")
		_check_routes(runner, host)
	module.exit_requested.emit()
	await TestSupport.wait_for_scene(runner, TestSupport.GAME_PICKER_SCRIPT)

func _check_routes(runner: Node, host: Node) -> void:
	var module: RrfModule = host.module
	var clock: TlcClock = host.game_host.clock
	module.replace_screen("hub")
	clock.step_ticks(1)
	runner.assert_true(module.cursors.cursor_names().size() == 10 and module.cursors.current_name == str(RrfAssets.CursorNumber.ARROW), "RRF loads its cursors and shows the arrow")
	for screen_name in RrfModule.screen_names():
		if BUILT_SCREENS.has(screen_name):
			continue
		runner.assert_true(module.show_screen(screen_name), screen_name + " is a known screen")
		clock.step_ticks(1)
		var top = module.flow.top_screen()
		runner.assert_true(top is RrfPlaceholderScreen and top.screen_name == screen_name, screen_name + " shows its placeholder")
		module.handle_back()
		clock.step_ticks(1)
		var action = RrfLeaveRules.back_action(screen_name)
		match action.kind:
			RrfLeaveRules.BackAction.ROUTE:
				var reached = module.trip.destination if module.current_screen == "travel" else module.current_screen
				runner.assert_true(reached == action.target, screen_name + " leads out")
			RrfLeaveRules.BackAction.SCREEN:
				if screen_name == "finale":
					runner.assert_true(module.is_asking(), screen_name + " asks")
					module.close_overlay()
					clock.step_ticks(1)
		module.replace_screen("hub")
		clock.step_ticks(1)
	runner.assert_true(not module.show_screen("nowhere"), "an unknown screen is refused")

func _test_timer(runner: Node) -> void:
	var fast = RrfRepeatingTimer.create(50)
	var uneven = RrfRepeatingTimer.create(250)
	var firings = range(5).map(func(_tick): return uneven.advance(RrfScreen.TICK_MILLISECONDS))
	runner.assert_true(fast.advance(RrfScreen.TICK_MILLISECONDS) == 2 and firings == [0, 0, 1, 0, 1], "the repeating timer keeps its remainder")

func _test_random_pick(runner: Node) -> void:
	var random_pick = RrfRandomPick.new()
	random_pick.random.seed = 7
	var picks = range(10).map(func(_index): return random_pick.pick("welcome", 5))
	var first = picks.slice(0, 5)
	first.sort()
	runner.assert_true(first == [0, 1, 2, 3, 4] and picks.slice(0, 5) == picks.slice(5), "the pick cycles through every choice")
	runner.assert_true(random_pick.pick("single", 1) == 0 and random_pick.pick("single", 1) == 0, "a single choice repeats")
