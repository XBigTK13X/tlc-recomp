class_name RrsEmailLetter
extends RefCounted

enum Placing { WRONG, PLACED, SWAPPED }
enum Verdict { INCOMPLETE, ODD, SENSIBLE }

const EMPTY = 1
const BLANK_COUNT = 6
const POINTS_PER_BLANK = 50
const LEFT = "left"
const RIGHT = "right"
const SIDES = [LEFT, RIGHT]
const TURN_STEPS = {LEFT: -1, RIGHT: 1}
const STORED_BLANKS = "blanks"

var blanks: Array[int] = []
var words: Dictionary = {LEFT: 0, RIGHT: 0}
var mistakes = 0
var was_sent = false
var was_reminded = false
var replaced = EMPTY

var _word_count = 0
var _first_events: Dictionary = {}
var _blank_sides: Array = []
var _accepted: Array = []

static func create(level_row: Dictionary) -> RrsEmailLetter:
	var letter = RrsEmailLetter.new()
	letter._word_count = int(level_row[RrsAssets.EMAIL_FIELD_WORD_COUNT])
	for ii in SIDES.size():
		var tray: Dictionary = level_row[RrsAssets.EMAIL_FIELD_TRAYS][ii]
		letter._first_events[SIDES[ii]] = int(tray[RrsAssets.EMAIL_FIELD_FIRST_EVENT])
	letter._blank_sides = level_row[RrsAssets.EMAIL_FIELD_BLANK_SIDES].duplicate()
	for events in level_row[RrsAssets.EMAIL_FIELD_ACCEPTED]:
		letter._accepted.append(events.map(func(event): return int(event)))
	letter.blanks.resize(BLANK_COUNT)
	letter.blanks.fill(EMPTY)
	return letter

static func restore(level_row: Dictionary, stored: Variant) -> RrsEmailLetter:
	if not stored is Dictionary or not stored.get(STORED_BLANKS) is Array:
		return null
	var kept: Array = stored[STORED_BLANKS]
	if kept.size() != BLANK_COUNT:
		return null
	var letter = create(level_row)
	for ii in BLANK_COUNT:
		if not letter._fits(ii, kept[ii]):
			return null
		letter.blanks[ii] = int(kept[ii])
	return letter

func to_store() -> Dictionary:
	return {STORED_BLANKS: blanks.duplicate()}

func event_of(side: String) -> int:
	return _first_events[side] + words[side]

func turn(side: String) -> void:
	words[side] = RrsEmailRules.turned(words[side], TURN_STEPS[side], _word_count)

func side_of(blank: int) -> String:
	return _blank_sides[blank]

func lift(blank: int) -> int:
	var event = blanks[blank]
	blanks[blank] = EMPTY
	return event

func place(blank: int, side: String, event: int) -> int:
	replaced = EMPTY
	if side != side_of(blank):
		mistakes += 1
		return Placing.WRONG
	var previous = blanks[blank]
	blanks[blank] = event
	if previous == EMPTY or previous == event:
		return Placing.PLACED
	replaced = previous
	return Placing.SWAPPED

func return_to_tray(side: String, event: int) -> void:
	words[side] = event - _first_events[side]

func filled_count() -> int:
	return BLANK_COUNT - blanks.count(EMPTY)

func is_full() -> bool:
	return filled_count() == BLANK_COUNT

func is_sensible() -> bool:
	for ii in BLANK_COUNT:
		if blanks[ii] not in _accepted[ii]:
			return false
	return true

func earned() -> int:
	return filled_count() * POINTS_PER_BLANK

func possible() -> int:
	return BLANK_COUNT * POINTS_PER_BLANK

func send() -> int:
	if not is_full():
		return Verdict.INCOMPLETE
	was_sent = true
	return Verdict.SENSIBLE if is_sensible() else Verdict.ODD

func asks_before_leaving() -> bool:
	if not is_full() or was_sent or was_reminded:
		return false
	was_reminded = true
	return true

func _fits(blank: int, value: Variant) -> bool:
	if not (value is int or value is float) or value != int(value):
		return false
	var first_event: int = _first_events[side_of(blank)]
	return int(value) == EMPTY or (int(value) >= first_event and int(value) < first_event + _word_count)
