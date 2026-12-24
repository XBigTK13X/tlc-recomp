class_name RrfMissingNotesRules
extends RefCounted

enum Outcome { RIGHT, WRONG, COMPLETE }

const GAP = -1
const NO_PLACE = -1
const KEY_COUNT = 8
const PHRASE_COUNT = 4
const GAP_HALVES = [[1, 1], [1, 0], [1, 0, 1]]
const FIRST_PLACE_TICK = 1
const PLACE_TICKS = 10
const PLACE_PERIOD_TICKS = 11
const HALF_PAUSE_TICKS = 9
const ROW_TICKS_PER_NOTE = 22
const ROW_EXTRA_TICKS = 9

var _table: Dictionary
var _random_pick: RrfRandomPick
var _tune = 0
var _phrase = 0
var _current = NO_PLACE
var _pressed_key = GAP
var _notes: Array[int] = []
var _shown: Array[int] = []

static func create(table: Dictionary, random_pick: RrfRandomPick) -> RrfMissingNotesRules:
	var rules = RrfMissingNotesRules.new()
	rules._table = table
	rules._random_pick = random_pick
	return rules

static func place_frame(place: int, half: int) -> int:
	return place + (1 if place >= half else 0)

static func note_frame(shown_note: int) -> int:
	return shown_note + 1

func deal(level: int) -> void:
	if _phrase == 0:
		_tune = _random_pick.pick("missing_notes_tune", _table["tunes"].size())
	_current = NO_PLACE
	_notes.clear()
	var phrase_notes: Array = _table["tunes"][_tune]["phrases"][_phrase]
	for half in 2:
		for note in phrase_notes:
			_notes.append(int(note))
	_shown = _notes.duplicate()
	_cut_gaps(level, phrase_notes.size())

func tune() -> int:
	return _tune

func phrase() -> int:
	return _phrase

func notes() -> Array[int]:
	return _notes.duplicate()

func shown() -> Array[int]:
	return _shown.duplicate()

func begin() -> void:
	_current = 0

func current() -> int:
	return _current

func press(key: int) -> bool:
	_pressed_key = key
	return _current != NO_PLACE and _notes[_current] == key

func resolve() -> int:
	if _current == NO_PLACE or _notes[_current] != _pressed_key:
		_current = 0
		return Outcome.WRONG
	_current += 1
	if _current < _notes.size():
		return Outcome.RIGHT
	_current = NO_PLACE
	return Outcome.COMPLETE

func finish_phrase() -> bool:
	_phrase = (_phrase + 1) % PHRASE_COUNT
	return _phrase == 0

func playing_steps() -> Array[Dictionary]:
	var steps: Array[Dictionary] = [{"tick": 0, "place": NO_PLACE}]
	var half = _half()
	for place in _notes.size():
		var tick = FIRST_PLACE_TICK + PLACE_PERIOD_TICKS * place + (HALF_PAUSE_TICKS if place >= half else 0)
		steps.append({"tick": tick, "place": place})
		steps.append({"tick": tick + PLACE_TICKS, "place": NO_PLACE})
	return steps

func playing_length() -> int:
	return ROW_TICKS_PER_NOTE * _half() + ROW_EXTRA_TICKS

func _half() -> int:
	return _notes.size() >> 1

func _cut_gaps(level: int, half: int) -> void:
	var used: Array[int] = []
	var halves: Array = GAP_HALVES[level - 1]
	for number in halves.size():
		var site = "missing_notes_gap_%d_%d" % [level, number + 1]
		var index = _random_pick.pick(site, half)
		while used.has(index):
			index = _random_pick.pick(site, half)
		used.append(index)
		_shown[halves[number] * half + index] = GAP
