extends RefCounted

const ROUTES_PREFIX = "--routes="
const ONLY_PREFIX = "--only="
const LIFECYCLE_FLAG = "--lifecycle"
const TestSupport = preload("res://testing/suites/test_support.gd")
const ErrorCounter = preload("res://testing/suites/error_counter.gd")
const Rr1ExitRoutes = preload("res://testing/suites/rr1_exit_routes.gd")
const Rr2ExitRoutes = preload("res://testing/suites/rr2_exit_routes.gd")
const Rr3ExitRoutes = preload("res://testing/suites/rr3_exit_routes.gd")
const RrkExitRoutes = preload("res://testing/suites/rrk_exit_routes.gd")
const RrfExitRoutes = preload("res://testing/suites/rrf_exit_routes.gd")
const RrsExitRoutes = preload("res://testing/suites/rrs_exit_routes.gd")
const BackToBackStress = preload("res://testing/suites/back_to_back_stress.gd")
const CYCLE_COUNT = 56
const TICKS_PER_CYCLE = 300
const MEMORY_GROWTH_LIMIT_BYTES = 5 * 1024 * 1024
const PORTAL_SERVICE_COUNT = 4
const RETAIL_REGISTRY_PATH = "res://retail/registry.json"
const RR1_GAME_ID = "rr1"
const RR2_GAME_ID = "rr2"
const RR3_GAME_ID = "rr3"
const RRK_GAME_ID = "rrk"
const RRF_GAME_ID = "rrf"
const RRS_GAME_ID = "rrs"
const EXIT_ROUTES = {RR1_GAME_ID: Rr1ExitRoutes, RR2_GAME_ID: Rr2ExitRoutes, RR3_GAME_ID: Rr3ExitRoutes, RRK_GAME_ID: RrkExitRoutes, RRF_GAME_ID: RrfExitRoutes, RRS_GAME_ID: RrsExitRoutes}

func run(runner: Node) -> void:
	RrkSheetLoader.decoded_cache = null
	TestSupport.use_fixture_registry()
	if TestSupport.argument_list(ROUTES_PREFIX).is_empty():
		await _stress(runner, TestSupport.FIXTURE_GAME_ID, "")
	if _retail_requested():
		await _stress_retail(runner)
	else:
		print("SKIP: retail lifecycle stress runs only with " + LIFECYCLE_FLAG)
	TestSupport.use_fixture_registry()
	TestSupport.clear_scene()

func _retail_requested() -> bool:
	if OS.get_cmdline_user_args().has(LIFECYCLE_FLAG) or not TestSupport.argument_list(ROUTES_PREFIX).is_empty():
		return true
	return Array(TestSupport.argument_list(ONLY_PREFIX)).any(func(part): return "game_lifecycle_tests".contains(part))

func _stress_retail(runner: Node) -> void:
	if not _load_retail_registry(RR1_GAME_ID):
		print("SKIP: no RR1 pack in " + RETAIL_REGISTRY_PATH + ", RR1 lifecycle stress not run")
	else:
		await _stress(runner, RR1_GAME_ID, "RR1 ")
	if not _load_retail_registry(RR2_GAME_ID):
		print("SKIP: no RR2 pack in " + RETAIL_REGISTRY_PATH + ", RR2 lifecycle stress not run")
	else:
		await _stress(runner, RR2_GAME_ID, "RR2 ")
	if not _load_retail_registry(RR3_GAME_ID):
		print("SKIP: no RR3 pack in " + RETAIL_REGISTRY_PATH + ", RR3 lifecycle stress not run")
	else:
		await _stress(runner, RR3_GAME_ID, "RR3 ")
	if not _load_retail_registry(RRK_GAME_ID):
		print("SKIP: no RRK pack in " + RETAIL_REGISTRY_PATH + ", RRK lifecycle stress not run")
	else:
		await _stress(runner, RRK_GAME_ID, "RRK ")
	if not _load_retail_registry(RRF_GAME_ID):
		print("SKIP: no RRF pack in " + RETAIL_REGISTRY_PATH + ", RRF lifecycle stress not run")
	else:
		await _stress(runner, RRF_GAME_ID, "RRF ")
	if not _load_retail_registry(RRS_GAME_ID):
		print("SKIP: no RRS pack in " + RETAIL_REGISTRY_PATH + ", RRS lifecycle stress not run")
	else:
		await _stress(runner, RRS_GAME_ID, "RRS ")
	if not TestSupport.argument_list(ROUTES_PREFIX).is_empty():
		pass
	elif [RR1_GAME_ID, RR2_GAME_ID, RR3_GAME_ID, RRK_GAME_ID].all(_load_retail_registry):
		await BackToBackStress.new().run(runner)
	else:
		print("SKIP: RR1, RR2, RR3, and RRK packs are all needed, back to back stress not run")

func _load_retail_registry(game_id: String) -> bool:
	if not FileAccess.file_exists(RETAIL_REGISTRY_PATH):
		return false
	Portal.Registry.load_registry(RETAIL_REGISTRY_PATH)
	return Portal.Registry.available_games().any(func(entry): return entry.game_id == game_id)

func _routes(game_id: String) -> Array:
	var routes: Array = EXIT_ROUTES[game_id].all_routes()
	var wanted = TestSupport.argument_list(ROUTES_PREFIX)
	return routes if wanted.is_empty() else routes.filter(func(route): return wanted.has(route))

func _stress(runner: Node, game_id: String, label_prefix: String) -> void:
	var filtered = not TestSupport.argument_list(ROUTES_PREFIX).is_empty()
	if filtered and _routes(game_id).is_empty():
		return
	Portal.Scenes.goto(Portal.Scenes.GAME_PICKER)
	await TestSupport.wait_for_scene(runner, TestSupport.GAME_PICKER_SCRIPT)
	await _run_cycle(runner, game_id)
	await TestSupport.wait_frames(runner, 5)
	var baseline_orphans = Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	var baseline_memory = Performance.get_monitor(Performance.MEMORY_STATIC)
	var counter = ErrorCounter.new()
	OS.add_logger(counter)
	var all_ticks_ran = true
	var all_shutdowns_ran = true
	var all_packs_closed = true
	var all_returned = true
	var failed_routes: Array = []
	var cycle_count = CYCLE_COUNT
	if EXIT_ROUTES.has(game_id):
		cycle_count = _routes(game_id).size() if filtered else maxi(CYCLE_COUNT, _routes(game_id).size())
	for cycle_index in cycle_count:
		var route: String = _routes(game_id)[cycle_index % _routes(game_id).size()] if EXIT_ROUTES.has(game_id) else ""
		var result = await _run_cycle(runner, game_id, route)
		if not result.left_by_game:
			failed_routes.append(route)
		all_ticks_ran = all_ticks_ran and result.ticks_ran
		all_shutdowns_ran = all_shutdowns_ran and result.shut_down
		all_packs_closed = all_packs_closed and result.pack_closed
		all_returned = all_returned and result.returned
	await TestSupport.wait_frames(runner, 5)
	OS.remove_logger(counter)
	var orphans = Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	var memory_growth = Performance.get_monitor(Performance.MEMORY_STATIC) - baseline_memory
	runner.assert_true(all_ticks_ran, label_prefix + "every cycle runs " + str(TICKS_PER_CYCLE) + " simulated ticks")
	runner.assert_true(all_shutdowns_ran, label_prefix + "every cycle shuts the module down exactly once")
	runner.assert_true(all_packs_closed, label_prefix + "every cycle closes the pack")
	runner.assert_true(all_returned, label_prefix + "every cycle returns to the launcher")
	if EXIT_ROUTES.has(game_id):
		var route_names = _routes(game_id)
		runner.assert_true(route_names.size() <= cycle_count, label_prefix + "the cycles cover every exit route")
		runner.assert_true(failed_routes.is_empty(), label_prefix + "every exit route leaves the game as specified (failed: " + str(failed_routes) + ")")
	runner.assert_true(orphans == baseline_orphans, label_prefix + "orphan node count returns to baseline (" + str(orphans) + " vs " + str(baseline_orphans) + ")")
	runner.assert_true(memory_growth < MEMORY_GROWTH_LIMIT_BYTES, label_prefix + "memory growth over " + str(cycle_count) + " cycles is under 5 MB (" + str(int(memory_growth / 1024)) + " KB)")
	runner.assert_true(counter.error_count == 0, label_prefix + "no errors logged during the stress run (" + str(counter.error_count) + ") " + str(counter.messages.slice(0, 3)))
	runner.assert_true(Portal.get_child_count() == PORTAL_SERVICE_COUNT, label_prefix + "Portal autoload holds only its services after leaving games")
	runner.assert_true(runner.get_tree().root.find_child("Module", true, false) == null, label_prefix + "no game module survives in the tree")

func _run_cycle(runner: Node, game_id: String, route: String = "") -> Dictionary:
	var result = {"ticks_ran": false, "shut_down": false, "pack_closed": false, "returned": false, "left_by_game": true}
	var host = await TestSupport.enter_game(runner, {"game_id": game_id})
	if host == null:
		return result
	var module = host.module
	var pack = host.game_host.pack
	var clock = host.game_host.clock
	var ticks_before = clock.tick_count
	var module_ticks_before = module.tick_count if game_id == TestSupport.FIXTURE_GAME_ID else 0
	clock.step_ticks(TICKS_PER_CYCLE)
	if game_id == TestSupport.FIXTURE_GAME_ID:
		result.ticks_ran = module.tick_count - module_ticks_before == TICKS_PER_CYCLE
	else:
		result.ticks_ran = clock.tick_count - ticks_before == TICKS_PER_CYCLE
	if EXIT_ROUTES.has(game_id):
		var routes = EXIT_ROUTES[game_id].new()
		var chosen = route if route != "" else str(_routes(game_id)[0])
		result.left_by_game = routes.leave(host, chosen)
		if not result.left_by_game:
			module.exit_requested.emit()
	else:
		module.exit_requested.emit()
	if game_id == TestSupport.FIXTURE_GAME_ID:
		result.shut_down = module.shutdown_count == 1
	else:
		result.shut_down = module.flow.base_screen() == null and module.flow.overlays().is_empty()
	result.pack_closed = not pack.is_open()
	result.returned = await TestSupport.wait_for_scene(runner, TestSupport.GAME_PICKER_SCRIPT) != null
	return result
