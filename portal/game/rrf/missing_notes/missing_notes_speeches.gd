class_name RrfMissingNotesSpeeches
extends RefCounted

const MAT = "mat"
const PIERRE = "pierre"
const ROUND_CAP = 8

var _table: Dictionary
var _random_pick: RrfRandomPick
var _has_opened_tune = false

static func create(table: Dictionary, random_pick: RrfRandomPick) -> RrfMissingNotesSpeeches:
	var speeches = RrfMissingNotesSpeeches.new()
	speeches._table = table
	speeches._random_pick = random_pick
	return speeches

func greeting(first_visit: bool) -> Array[Dictionary]:
	if first_visit:
		var lines: Array = _table["first_visit"]
		return [_clip(PIERRE, lines[0]), _clip(MAT, lines[1])]
	return [_clip(PIERRE, _draw("missing_notes_greeting", _table["greetings"]))]

func opening(phrase: int) -> Array[Dictionary]:
	if phrase != 0:
		return [_clip(PIERRE, _draw("missing_notes_phrase_opening", _table["phrase_openings"]))]
	var openings: Array = _table["tune_openings"]
	var index = _random_pick.pick("missing_notes_tune_opening", openings.size())
	while not _has_opened_tune and index == int(_table["held_back_opening"]):
		index = _random_pick.pick("missing_notes_tune_opening", openings.size())
	_has_opened_tune = true
	return [_clip(PIERRE, openings[index])]

func wrong() -> Array[Dictionary]:
	return [_clip(PIERRE, _draw("missing_notes_wrong", _table["wrong"]))]

func praise() -> Array[Dictionary]:
	return [_clip(PIERRE, _draw("missing_notes_praise", _table["praise"]))]

func tune_complete(tune: int, rounds: int) -> Array[Dictionary]:
	var number = rounds
	if rounds >= ROUND_CAP:
		number = _random_pick.pick("missing_notes_round", ROUND_CAP)
	var played: Dictionary = _table["tunes"][tune]
	return [
		_clip(MAT, played["title"]),
		_clip(MAT, _table["round_remarks"][number]),
		_clip(MAT, played["song"]),
		_clip(MAT, _table["closing_gesture"]),
		_clip(PIERRE, _table["round_answers"][number]),
		_clip(PIERRE, _table["round_gestures"][number]),
	]

func help(level: int) -> Array[Dictionary]:
	return [_clip(MAT, _table["help"][level - 1])]

func idle() -> Array[Dictionary]:
	return [_clip(MAT, _draw("missing_notes_idle", _table["idle"]))]

func note_gesture(note: int) -> int:
	return int(_table["note_gestures"][note])

func _draw(site: String, clips: Array) -> String:
	return clips[_random_pick.pick(site, clips.size())]

func _clip(speaker: String, clip: String) -> Dictionary:
	return {"speaker": speaker, "clip": clip}
