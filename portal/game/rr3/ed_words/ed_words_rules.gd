class_name Rr3EdWordsRules
extends RefCounted

const SENTENCE_COUNT = 5
const CHOICE_COUNT = 3
const TRY_LIMIT = 3
const TYPED_LIMIT = 23
const POINTS_BY_WRONG_TRIES = [2, 2, 1]
const TARGET_POINTS = 10
const STORY_HISTORY_SIZE = 7
const ROUNDS_PER_DEADLINE = 7
const TYPED_ROW = 2
const BLANK = "________"
const PRAISE_WORD_COUNT = 3
const WHO_PART = 0
const DID_PART = 1
const WHERE_PART = 2
const WHEN_PART = 3
const HOW_PART = 4
const WHY_PART = 5
const DOES_PART = 6
const DO_PART = 7
const MAX_LEVEL = 3
const PLACEHOLDER = "%s"
const NAMED_PARTS = [WHO_PART, DID_PART, DOES_PART, DO_PART]

enum Phase { IDLE, PART, PHRASE, FILLED }
enum Outcome { IGNORED, CORRECT, WRONG, REVEALED }
enum Feedback { NONE, HAS_PART, WRONG_PART, NEEDS_OTHER, NEEDS_PLACE, NEEDS_TIME, NEEDS_WAY, NEEDS_REASON, NEEDS_PART }
enum Segment { TEXT, PHRASE, BLANK }

var level: int = 0
var story_index: int = -1
var story: Rr3EdWordsStory = null
var sentence_index: int = -1
var phase: Phase = Phase.IDLE
var choices: Array[int] = []
var correct_position: int = -1
var part_focus: int = 0
var phrase_focus: int = 0
var wrong_tries: int = 0
var points: int = 0
var last_feedback: Feedback = Feedback.NONE
var feedback_part: int = -1
var filled: Array[String] = []

var _rng: RandomNumberGenerator
var _history: Array[int]
var _stories: Array = []
var _earned_points: int = 0

static func create(start_level: int, words: Rr3Words, rng: RandomNumberGenerator, history: Array[int]) -> Rr3EdWordsRules:
	var rules = Rr3EdWordsRules.new()
	rules.level = clampi(start_level, 0, MAX_LEVEL)
	rules._rng = rng
	rules._history = history
	rules._stories = words.ed_words_stories(rules.level)
	return rules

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
	story = Rr3EdWordsStory.create(_stories[story_index])
	sentence_index = -1
	points = 0
	filled.clear()
	phase = Phase.IDLE
	_clear_sentence()
	return true

func next_sentence() -> bool:
	if story == null or phase == Phase.PART or phase == Phase.PHRASE:
		return false
	_clear_sentence()
	if sentence_index + 1 >= SENTENCE_COUNT:
		phase = Phase.IDLE
		return false
	sentence_index += 1
	choices.assign(story.sentences[sentence_index].parts)
	_shuffle(choices)
	correct_position = choices.find(correct_part())
	phase = Phase.PART
	return true

func correct_part() -> int:
	return story.sentences[sentence_index].parts[0] if story != null and sentence_index >= 0 else -1

func move_part_focus(step: int) -> int:
	part_focus = posmod(part_focus + step, CHOICE_COUNT)
	return part_focus

func choose_part(position: int) -> Outcome:
	if phase != Phase.PART or position < 0 or position >= choices.size():
		return Outcome.IGNORED
	if position == correct_position:
		last_feedback = Feedback.NONE
		feedback_part = -1
		phrase_focus = 0
		phase = Phase.PHRASE
		return Outcome.CORRECT
	wrong_tries += 1
	if wrong_tries >= TRY_LIMIT:
		last_feedback = Feedback.NEEDS_PART
		feedback_part = correct_part()
		phrase_focus = 0
		phase = Phase.PHRASE
		return Outcome.REVEALED
	if wrong_tries == 1:
		feedback_part = choices[position]
		last_feedback = Feedback.HAS_PART if NAMED_PARTS.has(feedback_part) else Feedback.WRONG_PART
	else:
		feedback_part = correct_part()
		last_feedback = _needed_feedback(feedback_part)
	return Outcome.WRONG

func phrase_options() -> Array[String]:
	var options: Array[String] = []
	if story != null and sentence_index >= 0:
		options.assign(story.sentences[sentence_index].phrases)
	return options

func move_phrase_focus(step: int) -> int:
	phrase_focus = posmod(phrase_focus + step, CHOICE_COUNT)
	return phrase_focus

func choose_phrase(row: int) -> bool:
	if phase != Phase.PHRASE or row < 0 or row >= TYPED_ROW:
		return false
	_fill(phrase_options()[row])
	return true

func type_phrase(text: String) -> bool:
	if phase != Phase.PHRASE or text.length() > TYPED_LIMIT:
		return false
	_fill(text)
	return true

func earned_points() -> int:
	return _earned_points

func story_segments() -> Array:
	var segments: Array = []
	if story == null:
		return segments
	var pieces = story.template.split(PLACEHOLDER)
	for ii in pieces.size():
		if not pieces[ii].is_empty():
			segments.append({"kind": Segment.TEXT, "text": pieces[ii]})
		if ii == pieces.size() - 1:
			break
		if ii < filled.size():
			segments.append({"kind": Segment.PHRASE, "text": filled[ii]})
		else:
			segments.append({"kind": Segment.BLANK, "text": BLANK})
	return segments

func plain_story() -> String:
	return "".join(story_segments().map(func(segment): return segment.text))

func story_earned() -> bool:
	return filled.size() == SENTENCE_COUNT and points == TARGET_POINTS

func praise_pose() -> int:
	return _rng.randi_range(0, 2 * level + 1)

func praise_word() -> int:
	return _rng.randi_range(0, PRAISE_WORD_COUNT - 1)

func _fill(text: String) -> void:
	_earned_points = POINTS_BY_WRONG_TRIES[wrong_tries] if wrong_tries < TRY_LIMIT else 0
	points += _earned_points
	filled.append(text)
	phase = Phase.FILLED

func _needed_feedback(part: int) -> Feedback:
	match part:
		WHERE_PART:
			return Feedback.NEEDS_PLACE
		WHEN_PART:
			return Feedback.NEEDS_TIME
		HOW_PART:
			return Feedback.NEEDS_WAY
		WHY_PART:
			return Feedback.NEEDS_REASON
	return Feedback.NEEDS_OTHER

func _draw_story_index() -> int:
	var drawn = _rng.randi_range(0, _stories.size() - 1)
	while _stories.size() > STORY_HISTORY_SIZE and _history.has(drawn):
		drawn = _rng.randi_range(0, _stories.size() - 1)
	return drawn

func _shuffle(items: Array[int]) -> void:
	for ii in range(items.size() - 1, 0, -1):
		var jj = _rng.randi_range(0, ii)
		var held = items[ii]
		items[ii] = items[jj]
		items[jj] = held

func _clear_sentence() -> void:
	choices.clear()
	correct_position = -1
	part_focus = 0
	phrase_focus = 0
	wrong_tries = 0
	last_feedback = Feedback.NONE
	feedback_part = -1
	_earned_points = 0
