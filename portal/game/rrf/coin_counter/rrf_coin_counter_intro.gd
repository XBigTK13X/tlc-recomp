class_name RrfCoinCounterIntro
extends RefCounted

const FIELD_FIRST_VISIT = "first_visit"
const BLINK_TICKS = 10
const BLINK_PERIOD = 2
const LIGHT_TICKS = 5

var is_first_visit = false
var _screen: RrfScreen = null
var _board: RrfCoinCounterBoard = null
var _talk: RrfCoinCounterTalk = null
var _speeches: RrfCoinCounterSpeeches = null
var _table: Dictionary = {}

static func create(screen: RrfScreen, board: RrfCoinCounterBoard, talk: RrfCoinCounterTalk, speeches: RrfCoinCounterSpeeches, table: Dictionary) -> RrfCoinCounterIntro:
	var intro = RrfCoinCounterIntro.new()
	intro._screen = screen
	intro._board = board
	intro._talk = talk
	intro._speeches = speeches
	intro._table = table
	return intro

func start(activity: String) -> void:
	is_first_visit = _screen.session().has_active() and _screen.session().is_first_visit(activity)
	if is_first_visit:
		_talk.say(_clips(0))
		_talk.add_action(_blink_arrows())
		_talk.say(_clips(1))
		_talk.add_action(_light_stands())
	else:
		_talk.say(_speeches.greeting())
	_talk.start()

func finish(activity: String) -> void:
	_screen.session().clear_first_visit(activity)
	_talk.rest_pose()

func _clips(part: int) -> Array[int]:
	var clips: Array[int] = []
	for clip_id in _table[FIELD_FIRST_VISIT][part]:
		clips.append(int(clip_id))
	return clips

func _blink_arrows() -> RrfQueueAction:
	var action = RrfQueueAction.counted(BLINK_TICKS, func(): pass, func(step: int):
		_board.show_all_arrows(RrfCoinCounterBoard.RED_FRAME if (step / BLINK_PERIOD) % 2 == 0 else RrfCoinCounterBoard.GREEN_FRAME))
	action.on_finish = _board.show_arrows
	return action

func _light_stands() -> RrfQueueAction:
	var action = RrfQueueAction.counted(LIGHT_TICKS * _board.stand_count(), func(): pass, func(step: int):
		if step % LIGHT_TICKS == 0:
			_board.light(step / LIGHT_TICKS))
	action.on_finish = _board.light.bind(RrfCoinCounterRules.NOTHING)
	return action
