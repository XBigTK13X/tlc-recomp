extends RefCounted

const TestSupport = preload("res://testing/suites/test_support.gd")
const RETAIL_REGISTRY_PATH = "res://retail/registry.json"
const PACK_PATHS = ["res://retail/rrs.tlczip", "res://retail/rr1.tlczip"]
const BUILT_FOR_A_PLAYER = ["skillway", "mirror_hall", "mirror", "runway", "science", "song", "closing"]

func run(runner: Node) -> void:
	if not FileAccess.file_exists(RETAIL_REGISTRY_PATH) or not PACK_PATHS.all(func(path): return FileAccess.file_exists(path)):
		print("SKIP: the RRS and RR1 retail packs are needed for the RRS module tests")
		return
	Portal.Registry.load_registry(RETAIL_REGISTRY_PATH)
	await _check_game(runner, "rrs", Vector2i(640, 480))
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
	if game_id == "rrs":
		await _check_routes(runner, host)
	module.exit_requested.emit()
	await TestSupport.wait_for_scene(runner, TestSupport.GAME_PICKER_SCRIPT)

func _check_routes(runner: Node, host) -> void:
	var module: RrsModule = host.module
	runner.assert_true(RrsModule.launcher_art(host.game_host.pack) != null, "RRS has launcher art")
	runner.assert_true(module.flow.base_screen() is RrsOpeningScreen, "RRS starts with its opening")
	runner.assert_true(host.game_host.sound_pool.voice_count == RrsModule.VOICE_COUNT, "RRS has its voices")
	runner.assert_true(module.cursors != null and module.cursors.current_name == RrsAssets.SHELL_CURSOR, "the base screen sets the cursor")
	for screen_name in RrsModule.screen_names():
		if screen_name in [RrsModule.FIRST_SCREEN, RrsModule.CLOSING_ROOM_SCREEN]:
			continue
		runner.assert_true(module.show_screen(screen_name), screen_name + " is a route")
		host.game_host.clock.ticked.emit(0)
		var top = module.flow.top_screen()
		if screen_name == RrsModule.SIGN_IN_SCREEN:
			runner.assert_true(top is RrsSignInScreen, screen_name + " shows the sign-in screen")
		elif screen_name == RrsModule.WORLD_SCREEN:
			runner.assert_true(top is RrsWorldScreen, screen_name + " shows the world")
		elif screen_name == RrsModule.BEZEL_OVERLAY:
			runner.assert_true(top is RrsBezel, screen_name + " shows the board")
		elif screen_name == RrsModule.OPTIONS_OVERLAY:
			runner.assert_true(top is RrsOptions, screen_name + " shows the options")
		elif screen_name == RrsModule.PROGRESS_SCREEN:
			runner.assert_true(top is RrsProgressScreen, screen_name + " shows the progress screen")
		elif screen_name in [RrsModule.REMOVE_SCREEN, RrsModule.FULL_SCREEN_NOTICE]:
			runner.assert_true(top is TlcFormDialog, screen_name + " shows its dialog")
		elif screen_name == RrsModule.QUIT_SCREEN:
			runner.assert_true(top is RrsQuitQuestion, screen_name + " shows the question")
		elif screen_name in BUILT_FOR_A_PLAYER and module.session.has_active():
			runner.assert_true(module.current_route.name == screen_name and not top is RrsPlaceholderScreen, screen_name + " shows its screen")
		else:
			runner.assert_true(top is RrsPlaceholderScreen and top.screen_name == screen_name, screen_name + " shows its placeholder")
		module.go_back()
		host.game_host.clock.ticked.emit(0)
		runner.assert_true(module.flow.top_screen() is RrsOpeningScreen, screen_name + " goes back")
	runner.assert_true(not module.show_screen("nowhere"), "an unknown screen is refused")
	_check_composition(runner, module)

func _check_composition(runner: Node, module: RrsModule) -> void:
	var screen: RrsScreen = module.flow.base_screen()
	var composition = module.composition(RrsAssets.WORLD_COMPOSITIONS[0])
	composition.build(screen)
	var placed = 0
	var sounded = -1
	for row_index in composition.rows.size():
		var row = composition.rows[row_index]
		if row.kind != "sequence":
			continue
		var actor = composition.row_actor(row_index)
		var corner_matches = actor != null
		if actor != null and row.position != null:
			actor.show_still(0)
			corner_matches = not actor.drawn_cels.is_empty() and actor.drawn_cels.back().position == Vector2i(int(row.position[0]), int(row.position[1]))
		if corner_matches:
			placed += 1
		if not row.sounds.is_empty() and sounded < 0:
			sounded = row_index
	runner.assert_true(placed > 0 and placed == composition.rows.filter(func(row): return row.kind == "sequence").size(), "every sequence row is placed by its corner")
	runner.assert_true(composition.region(1001).has_area() and composition.find_row(-9999) == -1, "regions are found by number")
	if sounded >= 0:
		var entry = composition.rows[sounded].sounds[0]
		composition.row_actor(sounded).cel_drawing.emit(int(entry.event))
		var first_handle = module.sound_handles.get(entry.key, -1)
		composition.row_actor(sounded).cel_drawing.emit(int(entry.event))
		runner.assert_true(first_handle >= 0 and module.sound_handles[entry.key] != first_handle and not module.host.sound_pool.is_active(first_handle), "a row sound plays at its event and restarts")
	composition.release(screen)
