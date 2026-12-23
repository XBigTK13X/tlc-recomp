class_name RrfWordProblemsReward
extends RefCounted

var is_running = false
var _screen: RrfScreen = null
var _activity = ""
var _rules: RrfWordProblemsRules = null
var _board: RrfWordProblemsBoard = null
var _clipboard: RrfWordProblemsClipboard = null
var _talk: RrfWordProblemsTalk = null

static func create(screen: RrfScreen, activity: String, rules: RrfWordProblemsRules, board: RrfWordProblemsBoard, clipboard: RrfWordProblemsClipboard, talk: RrfWordProblemsTalk) -> RrfWordProblemsReward:
	var reward = RrfWordProblemsReward.new()
	reward._screen = screen
	reward._activity = activity
	reward._rules = rules
	reward._board = board
	reward._clipboard = clipboard
	reward._talk = talk
	return reward

func queue_show(play_sound: Callable) -> void:
	is_running = true
	_talk.add_sound(RrfAssets.WORD_PROBLEMS_BOARD_OUT_SOUND)
	_talk.play_track(RrfAssets.WORD_PROBLEMS_STEP_BACK_TRACK)
	_talk.add_action(_board.roll_out())
	_talk.add_action(_board.roll_in(_rules.problem().picture))
	_talk.play_track(RrfAssets.WORD_PROBLEMS_PEEK_TRACK)
	_talk.say(_rules.reward_speech(RrfWordProblemsRules.SPEAKER_CUB))
	_talk.add_action(_clipboard.slide_down(play_sound))
	_talk.play_track(RrfAssets.WORD_PROBLEMS_STEP_BACK_TRACK)
	_talk.add_step(_talk.stand_behind)
	_talk.rabbit_arrives()
	_talk.say(_rules.reward_speech(RrfWordProblemsRules.SPEAKER_RABBIT))
	_talk.add_action(_board.push())
	_talk.add_action(_clipboard.slide_up(play_sound))

func count_round(done: Callable) -> void:
	is_running = false
	_screen.session().count_round(_activity)
	_screen.module.play_hour_movie(done)

func queue_completion() -> void:
	_talk.say_sounds(RrfHourMovie.completion_sounds(_screen.session(), _activity))
