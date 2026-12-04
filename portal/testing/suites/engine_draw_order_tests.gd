extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const STILL_TRACK = [[[0, 0, 0]]]

func run(runner: Node) -> void:
	var stage = EngineTestSupport.synthetic_stage()
	var back_late = EngineTestSupport.synthetic_actor(stage, STILL_TRACK, 2)
	var front = EngineTestSupport.synthetic_actor(stage, STILL_TRACK, 7)
	var back_early = EngineTestSupport.synthetic_actor(stage, STILL_TRACK, 2)
	var bottom = EngineTestSupport.synthetic_actor(stage, STILL_TRACK, 0)
	for actor in [back_late, front, back_early, bottom]:
		actor.show_still(0)
	runner.assert_true(stage.active_actors() == [bottom, back_late, back_early, front], "actors sort by ascending layer and equal layers keep insertion order")
	runner.assert_true(_z_indices([bottom, back_late, back_early, front]) == [0, 1, 2, 3], "z_index follows the draw list, so higher layers draw on top")
	back_late.layer = 2
	runner.assert_true(stage.active_actors() == [bottom, back_early, back_late, front], "setting a layer reinserts the actor after the others in that layer")
	front.layer = 1
	runner.assert_true(stage.active_actors() == [bottom, front, back_early, back_late] and _z_indices([bottom, front, back_early, back_late]) == [0, 1, 2, 3], "changing a layer re-sorts the draw list")
	back_early.stop()
	back_early.show_still(0)
	runner.assert_true(stage.active_actors() == [bottom, front, back_late, back_early], "a reactivated actor goes after the actors already in its layer")
	runner.assert_true(stage.text_layer.z_index > stage.active_actors().size() and stage.background.z_index < bottom.z_index + 1, "text draws above every actor and the background below")
	stage.free()

func _z_indices(actors: Array) -> Array:
	var result: Array = []
	for actor in actors:
		result.append(actor.z_index)
	return result
