class_name RrfBoardMeasureReward
extends RefCounted

const WORK_SITE = "board_measure_work"

var _screen: RrfScreen = null
var _scene: RrfBoardMeasureScene = null
var _rack: RrfBoardMeasureRack = null
var _rules: RrfBoardMeasureRules = null
var _talk: RrfBoardMeasureTalk = null
var _play_effect = Callable()
var _next_project = Callable()
var _table: Dictionary = {}
var _is_pushed = false
var _is_finishing = false

static func create(screen: RrfScreen, table: Dictionary, scene: RrfBoardMeasureScene, rack: RrfBoardMeasureRack, rules: RrfBoardMeasureRules, talk: RrfBoardMeasureTalk, play_effect: Callable, next_project: Callable) -> RrfBoardMeasureReward:
	var reward = RrfBoardMeasureReward.new()
	reward._screen = screen
	reward._scene = scene
	reward._rack = rack
	reward._rules = rules
	reward._talk = talk
	reward._play_effect = play_effect
	reward._next_project = next_project
	reward._table = table
	return reward

func add_step(queue: RrfClipQueue, step_name: String) -> void:
	match step_name:
		RrfBoardMeasureSpeeches.STEP_CLOUD_CLOSE:
			_scene.add_cloud(queue, RrfAssets.BOARD_MEASURE_CLOUD_CLOSE_SHEET)
		RrfBoardMeasureSpeeches.STEP_CLOUD_OPEN:
			_scene.add_cloud(queue, RrfAssets.BOARD_MEASURE_CLOUD_OPEN_SHEET)
		RrfBoardMeasureSpeeches.STEP_WORK:
			queue.add_action(RrfQueueAction.create(_work))
		RrfBoardMeasureSpeeches.STEP_CHANGE:
			queue.add_action(RrfQueueAction.create(_change))
		RrfBoardMeasureSpeeches.STEP_GONE:
			queue.add_action(RrfQueueAction.create(_gone))
		RrfBoardMeasureSpeeches.STEP_BEHIND:
			queue.add_action(RrfQueueAction.create(_talk.rabbit.set_layer.bind(RrfAssets.BOARD_MEASURE_RABBIT_BEHIND_LAYER)))
		RrfBoardMeasureSpeeches.STEP_PUSH:
			queue.add_action(_push())

func finish(deal: Callable, done: Callable) -> void:
	if _is_finishing:
		return
	_is_finishing = true
	_talk.rest()
	deal.call()
	_screen.module.play_hour_movie(func():
		_is_finishing = false
		done.call())

func _work() -> void:
	_rack.remove(_rules.delivered())
	_talk.babs.hide()
	_play_effect.call(RrfAssets.BOARD_MEASURE_WORK_SOUNDS[_screen.pick(WORK_SITE, RrfAssets.BOARD_MEASURE_WORK_SOUNDS.size())])
	_scene.start_sparks()

func _change() -> void:
	if _is_pushed:
		_is_pushed = false
		_scene.project_actor.set_base_position(Vector2i.ZERO)
		_scene.show_project(_next_project.call(), 0)
	else:
		_scene.show_project(_scene.project, _scene.built)
	_talk.babs.rest(RrfBoardMeasureTalk.REST_POSE)

func _push() -> RrfQueueAction:
	var progress = {"tick": -1, "track": null}
	var actor = _scene.project_actor
	var left = func(): return actor.sheet.frame_front_cel(RrfBoardMeasureScene.FIRST_TRACK, _scene.built).offset_x + actor.base_position.x
	var begin = func():
		progress.tick = 0
		var gesture = str(_table["gestures"]["push"][_scene.project])
		progress.track = _screen.module.clips().clip(gesture).track
		_play_effect.call(RrfAssets.BOARD_MEASURE_PUSH_SOUND)
	var step = func():
		var steps: Array = _table["push_steps"]
		actor.move_to(actor.base_position + Vector2i(int(steps[progress.tick % steps.size()]), 0))
		_talk.rabbit.show_track_frame(progress.track, progress.tick)
		progress.tick += 1
	var busy = func(): return progress.tick >= 0 and left.call() < RrfAssets.NATIVE_SIZE.x
	var finish_push = func():
		_is_pushed = true
		_talk.rabbit.set_layer(RrfAssets.BOARD_MEASURE_RABBIT_LAYER)
	return RrfQueueAction.create(begin, step, busy, finish_push)

func _gone() -> void:
	_play_effect.call(RrfAssets.BOARD_MEASURE_GONE_SOUND)
	_rack.remove(_rules.delivered())
	_rules.remove_delivered()
