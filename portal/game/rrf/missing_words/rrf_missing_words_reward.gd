class_name RrfMissingWordsReward
extends RefCounted

var is_due = false
var _is_asked = false
var _screen: RrfScreen = null
var _activity = ""

static func create(screen: RrfScreen, activity: String) -> RrfMissingWordsReward:
	var reward = RrfMissingWordsReward.new()
	reward._screen = screen
	reward._activity = activity
	return reward

func count_round() -> void:
	_screen.session().count_round(_activity)
	is_due = true

func finish_speech(talk: RrfMissingWordsTalk, done: Callable) -> void:
	if _is_asked:
		return
	_is_asked = true
	talk.rest()
	_screen.module.play_hour_movie(done)

func complete(talk: RrfMissingWordsTalk) -> void:
	is_due = false
	_is_asked = false
	talk.say_sounds(RrfHourMovie.completion_sounds(_screen.session(), _activity))
