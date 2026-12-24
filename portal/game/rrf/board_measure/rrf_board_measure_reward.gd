class_name RrfBoardMeasureReward
extends RefCounted

const WORK_SITE = "board_measure_work"

var _screen: RrfScreen = null
var _scene: RrfBoardMeasureScene = null
var _rack: RrfBoardMeasureRack = null
var _rules: RrfBoardMeasureRules = null
var _talk: RrfBoardMeasureTalk = null
var _play_effect = Callable()

static func create(screen: RrfScreen, scene: RrfBoardMeasureScene, rack: RrfBoardMeasureRack, rules: RrfBoardMeasureRules, talk: RrfBoardMeasureTalk, play_effect: Callable) -> RrfBoardMeasureReward:
	var reward = RrfBoardMeasureReward.new()
	reward._screen = screen
	reward._scene = scene
	reward._rack = rack
	reward._rules = rules
	reward._talk = talk
	reward._play_effect = play_effect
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

func _work() -> void:
	_rack.remove(_rules.delivered())
	_talk.babs.hide()
	_play_effect.call(RrfAssets.BOARD_MEASURE_WORK_SOUNDS[_screen.pick(WORK_SITE, RrfAssets.BOARD_MEASURE_WORK_SOUNDS.size())])
	_scene.start_sparks()

func _change() -> void:
	_scene.show_project(_scene.project, _scene.built)
	_talk.babs.rest(RrfBoardMeasureTalk.REST_POSE)

func _gone() -> void:
	_play_effect.call(RrfAssets.BOARD_MEASURE_GONE_SOUND)
	_rack.remove(_rules.delivered())
	_rules.remove_delivered()
