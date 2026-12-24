class_name RrfMissingNotesPlaying
extends RefCounted

const HANDS_UP_FRAME = 0
const PRESSING_FRAME = 1

var _rules: RrfMissingNotesRules = null
var _board: RrfMissingNotesBoard = null
var _talk: RrfMissingNotesTalk = null
var _play_effect = Callable()
var _note_sounds: Array = []
var _gap_sound = ""

static func create(rules: RrfMissingNotesRules, board: RrfMissingNotesBoard, talk: RrfMissingNotesTalk, table: Dictionary, play_effect: Callable) -> RrfMissingNotesPlaying:
	var playing = RrfMissingNotesPlaying.new()
	playing._rules = rules
	playing._board = board
	playing._talk = talk
	playing._play_effect = play_effect
	playing._note_sounds = table["note_sounds"]
	playing._gap_sound = str(table["gap_sound"])
	return playing

func enqueue(done: Callable) -> void:
	var places = {}
	for step in _rules.playing_steps():
		places[step.tick] = step.place
	var advance = func(tick_number: int):
		if places.has(tick_number):
			_show(places[tick_number])
	var finish = func():
		_show(RrfMissingNotesRules.NO_PLACE)
		_talk.rest_pierre()
		done.call()
	_talk.add_action(RrfQueueAction.counted(_rules.playing_length(), func(): pass, advance))
	_talk.add_action(RrfQueueAction.create(finish))

func _show(place: int) -> void:
	_board.release()
	if place == RrfMissingNotesRules.NO_PLACE:
		_talk.pose_piano(HANDS_UP_FRAME)
		return
	_talk.pose_piano(PRESSING_FRAME)
	_board.light(place)
	var note = _rules.shown()[place]
	if note == RrfMissingNotesRules.GAP:
		_play_effect.call(_gap_sound)
		return
	_board.light_key(note)
	_play_effect.call(str(_note_sounds[note]))
