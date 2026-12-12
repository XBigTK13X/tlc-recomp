extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const RESTORE_PAGE_FLAG = 2
const NOT_ERASED_FLAG = 4
const MIRROR_FLAG = 1
const PERSISTENT_FLAGS = RESTORE_PAGE_FLAG | NOT_ERASED_FLAG

var _stage: TlcStage

func run(runner: Node) -> void:
	for test_name in [
		"_test_persistent_cel", "_test_opt_in", "_test_background_change", "_test_stamp_once",
		"_test_nested_repeat", "_test_replay_resets_second_counter", "_test_pack_field",
	]:
		_stage = EngineTestSupport.synthetic_stage()
		call(test_name, runner)
		_stage.free()

func _actor(track_events: Array, persistent_cel_flags: int = PERSISTENT_FLAGS) -> TlcActor:
	var actor = EngineTestSupport.synthetic_actor(_stage, track_events)
	actor.sheet.persistent_cel_flags = persistent_cel_flags
	return actor

func _tick(count: int = 1) -> void:
	for tick_index in count:
		_stage.step_actors()

func _stamped_positions() -> Array:
	var result: Array = []
	for sprite in _stage.stamped_cels():
		result.append(Vector2i(sprite.position))
	return result

func _test_persistent_cel(runner: Node) -> void:
	var actor = _actor([[
		[10, 10, 0, NOT_ERASED_FLAG], [20, 20, 1], [30, 30, 2, RESTORE_PAGE_FLAG], [0, 0, -12], [40, 40, 3, MIRROR_FLAG], [50, 50, 4], [0, 0, -1],
	]])
	actor.play(0)
	_tick()
	runner.assert_true(_stamped_positions() == [Vector2i(10, 10)] and EngineTestSupport.shown_cels(actor).is_empty(), "a flagged cel is stamped on the stage instead of held by the actor")
	_tick()
	runner.assert_true(_stamped_positions() == [Vector2i(10, 10)] and EngineTestSupport.shown_cels(actor) == [[1, 20, 20]], "a stamped cel survives the next frame")
	_tick(2)
	runner.assert_true(_stamped_positions() == [Vector2i(10, 10), Vector2i(30, 30)] and EngineTestSupport.shown_cels(actor).is_empty(), "stamped cels survive a yield")
	_tick()
	runner.assert_true(EngineTestSupport.shown_cels(actor) == [[3, 40, 40]], "the mirror flag alone does not stamp")
	_tick()
	runner.assert_true(EngineTestSupport.shown_cels(actor) == [[4, 50, 50]], "an unflagged cel is erased by the next frame")
	_tick()
	runner.assert_true(not actor.is_active() and _stamped_positions().size() == 2, "stamped cels survive the end of their actor")

func _test_opt_in(runner: Node) -> void:
	var actor = _actor([[[10, 10, 0, NOT_ERASED_FLAG], [0, 0, -1]]], 0)
	actor.play(0)
	_tick()
	runner.assert_true(_stamped_positions().is_empty() and EngineTestSupport.shown_cels(actor) == [[0, 10, 10]], "a sheet without persistent flags ignores cel flags")

func _test_background_change(runner: Node) -> void:
	var actor = _actor([[[10, 10, 0, NOT_ERASED_FLAG], [0, 0, -4]]])
	actor.play(0)
	_tick()
	_stage.set_background_texture(null)
	runner.assert_true(_stamped_positions().is_empty(), "a background change removes stamped cels")

func _test_stamp_once(runner: Node) -> void:
	var actor = _actor([[[10, 10, 0, NOT_ERASED_FLAG], [20, 20, 1, NOT_ERASED_FLAG], [0, 0, -2]]])
	actor.play(0)
	_tick(7)
	runner.assert_true(_stamped_positions() == [Vector2i(20, 20), Vector2i(10, 10)], "a repeated stamp is kept once and moves to the top")

func _nested_track() -> Array:
	return [
		[2, 0, -19], [1, 0, -7],
		[3, 0, -23], [2, 0, -22], [0, 0, 1], [0, 0, -24],
		[0, 0, 2], [0, 0, -20], [0, 0, -1],
	]

func _cel_order(actor: TlcActor) -> Array:
	var result: Array = []
	for tick_index in 20:
		_tick()
		if not actor.is_active():
			break
		result.append(actor.drawn_cels[0].cel)
	return result

func _test_nested_repeat(runner: Node) -> void:
	var actor = _actor([_nested_track()])
	actor.play(0)
	runner.assert_true(_cel_order(actor) == [1, 1, 1, 2, 1, 1, 1, 2], "nested repeats run the inner frames for every outer pass")

func _test_replay_resets_second_counter(runner: Node) -> void:
	var actor = _actor([_nested_track()])
	actor.play(0)
	_tick(2)
	actor.play(0)
	runner.assert_true(actor.second_repeat_counter == 0 and _cel_order(actor) == [1, 1, 1, 2, 1, 1, 1, 2], "replaying restarts both repeat counters")

func _test_pack_field(runner: Node) -> void:
	var description = {"tracks": [], "cels": [], "track_count": 0, "cel_count": 0, "meta": [], "uses_absolute_coordinates": false}
	var image = Image.create_empty(1, 1, false, Image.FORMAT_LA8)
	runner.assert_true(TlcAnimationSheet.from_pack_data("TEST:1", description, image).persistent_cel_flags == 0, "a packed sheet has no persistent flags by default")
	description["persistent_cel_flags"] = PERSISTENT_FLAGS
	runner.assert_true(TlcAnimationSheet.from_pack_data("TEST:1", description, image).persistent_cel_flags == PERSISTENT_FLAGS, "a packed sheet reads its persistent flags")
