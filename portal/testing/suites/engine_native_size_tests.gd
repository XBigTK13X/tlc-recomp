extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const EngineTextTests = preload("res://testing/suites/engine_text_tests.gd")
const WIDE_SIZE = Vector2i(640, 480)

class CornerScreen extends TlcShellScreen:
	var events: Array = []

	func enter() -> void:
		hotspots.add_rect("whole", full_screen())

	func on_hotspot(spot_name: String) -> void:
		events.append(spot_name)

func run(runner: Node) -> void:
	_test_actor_clip(runner)
	_test_hotspot(runner)
	_test_dialog_center(runner)
	_test_default_size(runner)

func _wide_stage() -> TlcStage:
	var stage = EngineTestSupport.synthetic_stage()
	stage.native_size = WIDE_SIZE
	return stage

func _test_actor_clip(runner: Node) -> void:
	var stage = _wide_stage()
	var actor = EngineTestSupport.synthetic_actor(stage, [[[0, 0, 0], [0, 0, -1]]])
	actor.set_base_position(Vector2i(600, 100))
	actor.play(0)
	stage.step_actors()
	runner.assert_true(EngineTestSupport.shown_cels(actor) == [[0, 600, 100]], "a cel right of 512 but inside 640 is drawn on a 640 stage")
	var edge_actor = EngineTestSupport.synthetic_actor(stage, [[[0, 0, 0], [0, 0, -1]]])
	edge_actor.set_base_position(Vector2i(WIDE_SIZE.x, 100))
	edge_actor.play(0)
	stage.step_actors()
	runner.assert_true(EngineTestSupport.shown_cels(edge_actor).is_empty(), "a cel past the 640 edge is clipped")
	stage.free()

func _parts(runner: Node, size: Vector2i) -> Array:
	var clock = TlcClock.new()
	var stage = EngineTestSupport.synthetic_stage()
	stage.native_size = size
	var flow = TlcScreenFlow.create(stage, clock)
	runner.add_child(clock)
	runner.add_child(stage)
	stage.add_child(flow)
	var screen = CornerScreen.new()
	flow.goto(screen)
	return [flow, stage, clock, screen]

func _free_parts(runner: Node, parts: Array) -> void:
	parts[0].close_all()
	for part in [parts[1], parts[2]]:
		runner.remove_child(part)
		part.free()

func _test_hotspot(runner: Node) -> void:
	var parts = _parts(runner, WIDE_SIZE)
	var screen: CornerScreen = parts[3]
	runner.assert_true(screen.full_screen() == Rect2i(Vector2i.ZERO, WIDE_SIZE), "full_screen follows the stage size")
	runner.assert_true(screen.hotspots.spot_at(Vector2(600, 450)) == "whole", "a hotspot at (600, 450) hits on a 640x480 stage")
	runner.assert_true(screen.hotspots.spot_at(Vector2(640, 480)) == "", "a point outside the stage misses")
	_free_parts(runner, parts)

func _test_dialog_center(runner: Node) -> void:
	for size in [WIDE_SIZE, TlcStage.NATIVE_SIZE]:
		var parts = _parts(runner, size)
		var runs: Array[TlcTextBlock.Run] = [TlcTextBlock.text_run("AA AA", 0)]
		var style = TlcDialogStyle.create(EngineTextTests.synthetic_font())
		var dialog = TlcFormDialog.create(style, runs)
		dialog.add_button("ok", "A")
		parts[0].push_overlay(dialog)
		var rect = dialog.panel_rect
		var margin = size - rect.size
		runner.assert_true(rect.position == margin / 2, "a dialog is centered at " + str(size))
		runner.assert_true(dialog.hotspots.spot_at(Vector2(size) - Vector2.ONE) == TlcFormDialog.BACKDROP_SPOT, "the dialog backdrop covers the whole " + str(size) + " stage")
		_free_parts(runner, parts)

func _test_default_size(runner: Node) -> void:
	var stage = EngineTestSupport.synthetic_stage()
	runner.assert_true(stage.native_size == TlcStage.NATIVE_SIZE, "a stage defaults to 512x384")
	stage.free()
