class_name RrfMissingNotesReward
extends RefCounted

var _screen: RrfScreen = null
var _activity = ""
var _rules: RrfMissingNotesRules = null
var _speeches: RrfMissingNotesSpeeches = null
var _talk: RrfMissingNotesTalk = null
var _is_finishing = false

static func create(screen: RrfScreen, activity: String, rules: RrfMissingNotesRules, speeches: RrfMissingNotesSpeeches, talk: RrfMissingNotesTalk) -> RrfMissingNotesReward:
	var reward = RrfMissingNotesReward.new()
	reward._screen = screen
	reward._activity = activity
	reward._rules = rules
	reward._speeches = speeches
	reward._talk = talk
	return reward

func start() -> void:
	var speech = _speeches.praise()
	if _rules.finish_phrase():
		var rounds = _screen.session().rounds(_activity)
		_screen.session().count_round(_activity)
		speech.append_array(_speeches.tune_complete(_rules.tune(), rounds))
	_talk.say(speech)

func finish(deal: Callable, done: Callable) -> void:
	if _is_finishing:
		return
	_is_finishing = true
	_talk.rest()
	deal.call()
	_screen.module.play_hour_movie(func():
		_is_finishing = false
		_talk.say_sounds(RrfHourMovie.completion_sounds(_screen.session(), _activity))
		done.call())
