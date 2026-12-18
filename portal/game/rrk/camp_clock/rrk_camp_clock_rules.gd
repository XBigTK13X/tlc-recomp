class_name RrkCampClockRules
extends RefCounted

const STORY_ROUNDS = 3
const CHOICES = 3
const SET_COUNT = 15
const DIAL_HOURS = 12

enum Outcome { IGNORED, WRONG, RIGHT, STORY_DONE }

var row_index = -1

var _stories: Array = []
var _hours: Array = []
var _rng: RandomNumberGenerator = null
var _unused: Array[int] = []
var _recorded: Array[int] = []
var _choices: Array[int] = []
var _answer = 0
var _answered = true

static func create(table: Dictionary, rng: RandomNumberGenerator) -> RrkCampClockRules:
	var rules = RrkCampClockRules.new()
	rules._stories = table.stories
	rules._hours = table.hours
	rules._rng = rng
	return rules

static func dial_hour(hour_of_day: int) -> int:
	return hour_of_day % DIAL_HOURS

func new_story() -> void:
	var previous = row_index
	while row_index == previous:
		row_index = _rng.randi_range(0, _stories.size() - 1)
	_unused.clear()
	for triple_index in STORY_ROUNDS:
		_unused.append(triple_index)
	_recorded.clear()
	_choices.clear()
	_answer = 0
	_answered = true

func new_round() -> void:
	if _unused.is_empty():
		return
	var triple_index: int = _unused.pop_at(_rng.randi_range(0, _unused.size() - 1))
	var row: Array = _stories[row_index]
	var remaining: Array[int] = []
	for offset in CHOICES:
		remaining.append(int(row[triple_index * CHOICES + offset]))
	_answer = remaining[0]
	_choices.clear()
	while not remaining.is_empty():
		_choices.append(remaining.pop_at(_rng.randi_range(0, remaining.size() - 1)))
	_answered = false

func choices() -> Array[int]:
	return _choices.duplicate()

func answer_set() -> int:
	return _answer

func hour() -> int:
	return hour_of(_answer)

func hour_of(set_number: int) -> int:
	return int(_hours[set_number])

func choose(set_number: int) -> Outcome:
	if _answered:
		return Outcome.IGNORED
	if set_number != _answer:
		return Outcome.WRONG
	_answered = true
	_recorded.append(_answer)
	return Outcome.STORY_DONE if _recorded.size() == STORY_ROUNDS else Outcome.RIGHT

func recap_sets() -> Array[int]:
	var sets = _recorded.duplicate()
	sets.sort()
	return sets
