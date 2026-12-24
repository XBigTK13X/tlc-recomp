class_name RrfAnimalRiddlesReward
extends RefCounted

const LOG_STEP = 24

var _screen: RrfScreen = null
var _activity = ""
var _rules: RrfAnimalRiddlesRules = null
var _machine: RrfAnimalRiddlesMachine = null
var _board: RrfAnimalRiddlesBoard = null
var _talk: RrfAnimalRiddlesTalk = null
var _play_effect = Callable()
var _is_asked = false

static func create(screen: RrfScreen, activity: String, rules: RrfAnimalRiddlesRules, machine: RrfAnimalRiddlesMachine, board: RrfAnimalRiddlesBoard, talk: RrfAnimalRiddlesTalk, play_effect: Callable) -> RrfAnimalRiddlesReward:
	var reward = RrfAnimalRiddlesReward.new()
	reward._screen = screen
	reward._activity = activity
	reward._rules = rules
	reward._machine = machine
	reward._board = board
	reward._talk = talk
	reward._play_effect = play_effect
	return reward

func start() -> void:
	_is_asked = false
	_screen.session().count_round(_activity)
	_play_effect.call(RrfAssets.ANIMAL_RIDDLES_SOLVED_SOUND)
	_machine.rush()
	_talk.say(_rules.reward_speech())
	_talk.queue.add_action(_log_change())

func finish(deal: Callable, done: Callable) -> void:
	if _is_asked:
		return
	_is_asked = true
	_talk.rest()
	deal.call()
	_screen.module.play_hour_movie(done)

func say_completion() -> void:
	_talk.say_sounds(RrfHourMovie.completion_sounds(_screen.session(), _activity))

func _log_change() -> RrfQueueAction:
	var progress = {"moves": 0}
	var begin = func():
		progress.moves = ceili(float(RrfAssets.NATIVE_SIZE.x - _board.log_left()) / LOG_STEP)
		_board.hide_text()
		_board.show_next_log()
		_play_effect.call(RrfAssets.ANIMAL_RIDDLES_LOG_SOUND)
	var step = func():
		if progress.moves > 0:
			progress.moves -= 1
			_board.shift_logs(LOG_STEP)
			_machine.shift_log(LOG_STEP)
		else:
			progress.moves = -1
			_board.reset_logs()
		_board.draw(_machine)
	var busy = func(): return progress.moves >= 0
	return RrfQueueAction.create(begin, step, busy)
