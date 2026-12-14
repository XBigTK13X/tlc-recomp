class_name Rr3SneakPeekRules
extends RefCounted

const QUESTION_COUNT = 5
const ORDER_QUESTION_COUNT = 4
const CHOICE_COUNT = 3
const TRY_LIMIT = 3
const POINTS_BY_WRONG_TRIES = [2, 2, 1]
const TARGET_POINTS = 10
const STORY_HISTORY_SIZE = 7
const ROUNDS_PER_DEADLINE = 7
const MAX_LEVEL = 3
const WHO_PART = 0
const VERB_PARTS = [1, 6, 7]

enum Kind { ORDER, ENDING }
enum Outcome { IGNORED, CORRECT, WRONG, REVEALED }
enum Feedback { NONE, CHOSEN_ORDER, CORRECT_ORDER, WRONG_ORDER, NO_WHO, NO_VERB, CORRECT_SENTENCE }

var level: int = 0
var story_index: int = -1
var story: Rr3SneakPeekStory = null
var question_index: int = -1
var choices: Array = []
var correct_position: int = -1
var focus: int = 0
var wrong_tries: int = 0
var points: int = 0
var last_feedback: Feedback = Feedback.NONE
var feedback_parts: Array[int] = []

var _rng: RandomNumberGenerator
var _history: Array[int]
var _stories: Array = []
var _answered: bool = false
var _earned_points: int = 0

static func create(start_level: int, words: Rr3Words, rng: RandomNumberGenerator, history: Array[int]) -> Rr3SneakPeekRules:
	var rules = Rr3SneakPeekRules.new()
	rules.level = clampi(start_level, 0, MAX_LEVEL)
	rules._rng = rng
	rules._history = history
	rules._stories = words.peek_stories(rules.level)
	return rules

static func ending_feedback(parts: Array) -> Feedback:
	if not parts.has(WHO_PART):
		return Feedback.NO_WHO
	if not VERB_PARTS.any(func(part): return parts.has(part)):
		return Feedback.NO_VERB
	return Feedback.WRONG_ORDER

static func next_level(current_level: int) -> int:
	return mini(current_level + 1, MAX_LEVEL)

static func deadline_due(rounds: int) -> bool:
	return rounds >= ROUNDS_PER_DEADLINE

static func deadline_variant(old_level: int) -> int:
	return clampi(old_level, 0, MAX_LEVEL) + 1

func new_story() -> bool:
	if _stories.is_empty():
		return false
	story_index = _draw_story_index()
	_history.append(story_index)
	while _history.size() > STORY_HISTORY_SIZE:
		_history.pop_front()
	story = Rr3SneakPeekStory.create(_stories[story_index])
	question_index = -1
	points = 0
	_clear_question()
	return true

func next_question() -> bool:
	if story == null:
		return false
	_clear_question()
	question_index = mini(question_index + 1, QUESTION_COUNT)
	if question_index >= QUESTION_COUNT:
		return false
	var correct: Dictionary = story.sentences[question_index]
	choices = [correct]
	choices.append_array(story.wrong[question_index])
	_shuffle(choices)
	correct_position = choices.find_custom(func(choice): return is_same(choice, correct))
	return true

func question_kind() -> Kind:
	return Kind.ORDER if question_index < ORDER_QUESTION_COUNT else Kind.ENDING

func order_parts() -> Array[int]:
	var parts: Array[int] = []
	if correct_position >= 0:
		parts.assign(choices[correct_position].parts)
	return parts

func move_focus(step: int) -> int:
	focus = posmod(focus + step, CHOICE_COUNT)
	return focus

func choose(position: int) -> Outcome:
	if _answered or position < 0 or position >= choices.size():
		return Outcome.IGNORED
	focus = position
	feedback_parts.clear()
	if position == correct_position:
		_answered = true
		_earned_points = POINTS_BY_WRONG_TRIES[wrong_tries]
		points += _earned_points
		last_feedback = Feedback.NONE
		return Outcome.CORRECT
	wrong_tries += 1
	var is_order = question_kind() == Kind.ORDER
	if wrong_tries >= TRY_LIMIT:
		_answered = true
		last_feedback = Feedback.CORRECT_ORDER if is_order else Feedback.CORRECT_SENTENCE
		feedback_parts.assign(order_parts())
		return Outcome.REVEALED
	var chosen_parts: Array = choices[position].parts
	last_feedback = Feedback.CHOSEN_ORDER if is_order else ending_feedback(chosen_parts)
	feedback_parts.assign(chosen_parts)
	return Outcome.WRONG

func earned_points() -> int:
	return _earned_points

func story_earned() -> bool:
	return points >= TARGET_POINTS

func _draw_story_index() -> int:
	var drawn = _rng.randi_range(0, _stories.size() - 1)
	while _stories.size() > STORY_HISTORY_SIZE and _history.has(drawn):
		drawn = _rng.randi_range(0, _stories.size() - 1)
	return drawn

func _shuffle(items: Array) -> void:
	for ii in range(items.size() - 1, 0, -1):
		var jj = _rng.randi_range(0, ii)
		var held = items[ii]
		items[ii] = items[jj]
		items[jj] = held

func _clear_question() -> void:
	choices = []
	correct_position = -1
	focus = 0
	wrong_tries = 0
	last_feedback = Feedback.NONE
	feedback_parts.clear()
	_answered = false
	_earned_points = 0
