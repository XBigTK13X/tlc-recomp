extends RefCounted

const TestSupport = preload("res://testing/suites/test_support.gd")
const ErrorCounter = preload("res://testing/suites/error_counter.gd")
const CYCLE_COUNT = 20
const TICKS_PER_CYCLE = 300
const MEMORY_GROWTH_LIMIT_BYTES = 5 * 1024 * 1024
const PORTAL_SERVICE_COUNT = 4

func run(runner: Node) -> void:
	TestSupport.use_fixture_registry()
	Portal.Scenes.goto(Portal.Scenes.GAME_PICKER)
	await TestSupport.wait_for_scene(runner, TestSupport.GAME_PICKER_SCRIPT)
	await _run_cycle(runner)
	await TestSupport.wait_frames(runner, 5)
	var baseline_orphans = Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	var baseline_memory = Performance.get_monitor(Performance.MEMORY_STATIC)
	var counter = ErrorCounter.new()
	OS.add_logger(counter)
	var all_ticks_ran = true
	var all_shutdowns_ran = true
	var all_packs_closed = true
	var all_returned = true
	for cycle_index in CYCLE_COUNT:
		var result = await _run_cycle(runner)
		all_ticks_ran = all_ticks_ran and result.ticks == TICKS_PER_CYCLE
		all_shutdowns_ran = all_shutdowns_ran and result.shutdowns == 1
		all_packs_closed = all_packs_closed and result.pack_closed
		all_returned = all_returned and result.returned
	await TestSupport.wait_frames(runner, 5)
	OS.remove_logger(counter)
	var orphans = Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	var memory_growth = Performance.get_monitor(Performance.MEMORY_STATIC) - baseline_memory
	runner.assert_true(all_ticks_ran, "every cycle runs " + str(TICKS_PER_CYCLE) + " simulated ticks")
	runner.assert_true(all_shutdowns_ran, "every cycle calls module shutdown exactly once")
	runner.assert_true(all_packs_closed, "every cycle closes the pack")
	runner.assert_true(all_returned, "every cycle returns to the launcher")
	runner.assert_true(orphans == baseline_orphans, "orphan node count returns to baseline (" + str(orphans) + " vs " + str(baseline_orphans) + ")")
	runner.assert_true(memory_growth < MEMORY_GROWTH_LIMIT_BYTES, "memory growth over " + str(CYCLE_COUNT) + " cycles is under 5 MB (" + str(int(memory_growth / 1024)) + " KB)")
	runner.assert_true(counter.error_count == 0, "no errors logged during the stress run (" + str(counter.error_count) + ")")
	runner.assert_true(Portal.get_child_count() == PORTAL_SERVICE_COUNT, "Portal autoload holds only its services after leaving games")
	runner.assert_true(runner.get_tree().root.find_child("Module", true, false) == null, "no game module survives in the tree")
	TestSupport.clear_scene()

func _run_cycle(runner: Node) -> Dictionary:
	var result = {"ticks": -1, "shutdowns": -1, "pack_closed": false, "returned": false}
	var host = await TestSupport.enter_game(runner, {"game_id": TestSupport.FIXTURE_GAME_ID})
	if host == null:
		return result
	var module = host.module
	var pack = host.game_host.pack
	host.game_host.clock.step_ticks(TICKS_PER_CYCLE)
	result.ticks = module.tick_count
	module.exit_requested.emit()
	result.shutdowns = module.shutdown_count
	result.pack_closed = not pack.is_open()
	result.returned = await TestSupport.wait_for_scene(runner, TestSupport.GAME_PICKER_SCRIPT) != null
	return result
