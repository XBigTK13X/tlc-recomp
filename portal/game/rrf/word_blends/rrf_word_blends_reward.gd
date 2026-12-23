class_name RrfWordBlendsReward
extends RefCounted

const FIELD_REWARDS = "rewards"
const FIELD_SHEET = "sheet"

var is_due = false
var is_ending = false
var entry: Dictionary = {}
var _is_asked = false
var _screen: RrfScreen = null
var _activity = ""
var _table: Dictionary = {}
var _rules: RrfWordBlendsRules = null
var _board: RrfWordBlendsBoard = null

static func create(screen: RrfScreen, activity: String, table: Dictionary, rules: RrfWordBlendsRules, board: RrfWordBlendsBoard) -> RrfWordBlendsReward:
	var reward = RrfWordBlendsReward.new()
	reward._screen = screen
	reward._activity = activity
	reward._table = table
	reward._rules = rules
	reward._board = board
	return reward

func count_round() -> void:
	entry = _table[FIELD_REWARDS][_rules.reward_index(_screen.session().rounds(_activity))]
	_screen.session().count_round(_activity)
	is_due = true
	_board.show_reward(_screen.stage.pack.sheet(str(entry[FIELD_SHEET])))

func speak(talk: RrfWordBlendsTalk) -> void:
	talk.say_reward(entry, _board.reward)

func finish(talk: RrfWordBlendsTalk, done: Callable) -> void:
	if _is_asked:
		return
	_is_asked = true
	talk.rest()
	_screen.module.play_hour_movie(done)

func complete(talk: RrfWordBlendsTalk) -> void:
	is_due = false
	is_ending = true
	_is_asked = false
	talk.say_sounds(RrfHourMovie.completion_sounds(_screen.session(), _activity))
