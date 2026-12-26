extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const TALK_TRACK = [[0, 0, 0], [0, 0, 1], [0, 0, 2], [0, 0, 3], [0, 0, -4], [0, 0, 4], [0, 0, -1], [0, 0, 5]]
const FRAME_MILLISECONDS = 16

var _stage: TlcStage
var _actor: TlcActor
var _lips: RrsLips
var _finished_count: Array

func run(runner: Node) -> void:
	for test_name in [
		"_test_row_times", "_test_late_pass", "_test_index_limits", "_test_command_row", "_test_rest_at_end",
		"_test_stop", "_test_counting_without_showing", "_test_no_record", "_test_next_record",
	]:
		_stage = EngineTestSupport.synthetic_stage()
		_actor = EngineTestSupport.synthetic_actor(_stage, [TALK_TRACK])
		_actor.show_event(0)
		_lips = RrsLips.new()
		var counter = [0]
		_lips.finished.connect(func(): counter[0] += 1)
		_finished_count = counter
		call(test_name, runner)
		_stage.free()

func _cel() -> int:
	return _actor.drawn_cels[0].cel if _actor.drawn_cels.size() == 1 else -1

func _test_row_times(runner: Node) -> void:
	_lips.start([1, 2, 3], _actor, 0, 0)
	var changes: Array = []
	var shown = _cel()
	for frame_index in 40:
		_lips.advance(FRAME_MILLISECONDS)
		if _cel() != shown:
			shown = _cel()
			changes.append([(frame_index + 1) * FRAME_MILLISECONDS, shown])
	runner.assert_true(changes == [[128, 1], [256, 2], [384, 3], [512, 0]], "row n shows on the first frame at or after 125 * (n + 1) ms: %s" % [changes])

func _test_late_pass(runner: Node) -> void:
	_lips.start([1, 2, 3], _actor, 0, 0)
	_lips.advance(1000)
	var first = _cel()
	_lips.advance(0)
	var second = _cel()
	_lips.advance(0)
	runner.assert_true([first, second, _cel()] == [1, 2, 3] and _lips.is_running(), "a late driver shows one row per pass and skips none")

func _test_index_limits(runner: Node) -> void:
	_lips.start([1, 20, -5], _actor, 2, 0)
	_lips.advance(125)
	runner.assert_true(_cel() == 3 and _actor.event_index == 3, "the offset is added to the mouth")
	_lips.advance(125)
	runner.assert_true(_actor.event_index == 6 and _cel() == 3, "the index stops at the end event")
	_lips.advance(125)
	runner.assert_true(_actor.event_index == 0 and _cel() == 0, "the index does not go below zero")

func _test_command_row(runner: Node) -> void:
	_lips.start([2.0, 4.0, 5.0], _actor, 0, 0)
	_lips.advance(125)
	_lips.advance(125)
	runner.assert_true(_actor.event_index == 4 and _cel() == 2, "a row on a command keeps the picture")
	_lips.advance(125)
	runner.assert_true(_cel() == 4, "the next row draws again")

func _test_rest_at_end(runner: Node) -> void:
	_lips.start([2], _actor, 0, 1)
	_lips.advance(125)
	_lips.advance(124)
	runner.assert_true(_cel() == 2 and _finished_count[0] == 0, "the last row lasts its full time")
	_lips.advance(1)
	runner.assert_true(_cel() == 1 and _finished_count[0] == 1 and not _lips.is_running(), "after the last row the actor rests and the driver finishes")
	_lips.advance(1000)
	runner.assert_true(_finished_count[0] == 1, "a finished driver stays quiet")

func _test_stop(runner: Node) -> void:
	_lips.start([2, 3], _actor, 0, 0)
	_lips.advance(125)
	_lips.stop()
	_lips.advance(1000)
	runner.assert_true(_cel() == 2 and _finished_count[0] == 0 and not _lips.is_running(), "stop drops the record without resting")

func _test_counting_without_showing(runner: Node) -> void:
	_lips.counts_only = true
	_lips.start([1, 2, 3], _actor, 0, 1)
	_lips.advance(125)
	_lips.advance(125)
	runner.assert_true(_cel() == 0, "counted rows are not shown")
	_lips.counts_only = false
	_lips.advance(125)
	runner.assert_true(_cel() == 3, "showing again continues at the counted row")
	_lips.counts_only = true
	_lips.advance(125)
	runner.assert_true(_cel() == 3 and _finished_count[0] == 1, "counting only also leaves out the rest event")

func _test_no_record(runner: Node) -> void:
	var started = _lips.start([], _actor, 0, 1)
	_lips.advance(1000)
	runner.assert_true(not started and not _lips.is_running() and _cel() == 0 and _finished_count[0] == 0, "without a record nothing happens")

func _test_next_record(runner: Node) -> void:
	_lips.start([1, 2], _actor, 0, 0)
	_lips.advance(200)
	runner.assert_true(_lips.start([3], _actor, 0, 0), "a record starts over a running one")
	_lips.advance(124)
	runner.assert_true(_cel() == 1, "the new record counts from its own start")
	_lips.advance(1)
	runner.assert_true(_cel() == 3, "the new record shows its first row")
