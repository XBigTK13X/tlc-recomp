class_name Rr3ClueHoundsRules
extends RefCounted

const SENTENCE_COUNT = 5
const TRY_LIMIT = 3
const POINTS_BY_TRY = [2, 2, 1]
const TARGET_POINTS = 10
const STORY_HISTORY_SIZE = 7
const PICTURE_COUNT = 4
const ROUNDS_PER_DEADLINE = 7
const MYSTERY_TRY_LIMIT = 2
const MAX_LEVEL = 3
const WORD_LEVEL_FIRST = 2
const CAPTION_VARIANT_COUNT = 3
const PRAISE_COUNT = 4
const RARE_PRAISE_COUNT = 2
const RARE_PRAISE_ODDS = 16
const FINAL_MOVIE_LEVELS = [1, 2, 3, 3]

enum Outcome { IGNORED, CORRECT, WRONG, REVEALED }
enum Feedback { NONE, WRONG_FIRST, WRONG_SECOND, REVEAL_PHRASE, REVEAL_WORDS, NO_PHRASE, NO_WORD,
		ONE_WORD_OTHER, ONE_WORD_OTHERS, MANY_WORDS_OTHER, MANY_WORDS_OTHERS, NEED_MANY }
enum MysteryOutcome { IGNORED, NO_PICTURE, CORRECT, TRY_AGAIN, ANSWERED }

var level: int = 0
var story_index: int = -1
var text_id: int = 0
var sentence_index: int = -1
var sentence: Rr3ClueHoundsSentence = null
var target_group: int = -1
var try_index: int = 0
var points: int = 0
var selected: Array[bool] = []
var last_feedback: Feedback = Feedback.NONE
var feedback_part: int = -1
var needed_words: int = 0
var picture_order: Array[int] = []
var mystery_wrong: int = 0

var _rng: RandomNumberGenerator
var _history: Array[int]
var _stories: Array = []
var _story: Dictionary = {}
var _sentence_done: bool = false
var _mystery_open: bool = false

static func create(start_level: int, words: Rr3Words, rng: RandomNumberGenerator, history: Array[int]) -> Rr3ClueHoundsRules:
	var rules = Rr3ClueHoundsRules.new()
	rules.level = clampi(start_level, 0, MAX_LEVEL)
	rules._rng = rng
	rules._history = history
	rules._stories = words.clue_stories(rules.level)
	return rules

static func selects_phrases(for_level: int) -> bool:
	return for_level < WORD_LEVEL_FIRST

static func next_level(current_level: int) -> int:
	return mini(current_level + 1, MAX_LEVEL)

static func deadline_due(rounds: int) -> bool:
	return rounds >= ROUNDS_PER_DEADLINE

static func movie_levels(old_level: int) -> Array[int]:
	var levels: Array[int] = []
	if old_level >= MAX_LEVEL:
		levels.assign(FINAL_MOVIE_LEVELS)
	else:
		levels.append(next_level(old_level))
	return levels

func new_story() -> bool:
	if _stories.is_empty():
		return false
	story_index = _draw_story_index()
	_history.append(story_index)
	while _history.size() > STORY_HISTORY_SIZE:
		_history.pop_front()
	_story = _stories[story_index]
	text_id = int(_story.text_id)
	points = 0
	sentence_index = -1
	picture_order.clear()
	mystery_wrong = 0
	_mystery_open = false
	_clear_sentence()
	return true

func next_sentence() -> Rr3ClueHoundsSentence:
	var sentences: Array = _story.get("sentences", [])
	var sentence_count = mini(SENTENCE_COUNT, sentences.size())
	_clear_sentence()
	sentence_index = mini(sentence_index + 1, sentence_count)
	if sentence_index >= sentence_count:
		return null
	sentence = Rr3ClueHoundsSentence.create(sentences[sentence_index])
	selected.resize(sentence.words.size())
	selected.fill(false)
	target_group = _rng.randi_range(0, sentence.group_count() - 1)
	return sentence

func toggle(word: int) -> bool:
	if sentence == null or word < 0 or word >= selected.size():
		return false
	if not selects_phrases(level):
		selected[word] = not selected[word]
		return true
	var was_selected = selected[word]
	selected.fill(false)
	if not was_selected:
		for ii in sentence.group_words(sentence.word_groups[word]):
			selected[ii] = true
	return true

func submit() -> Outcome:
	if sentence == null or _sentence_done:
		return Outcome.IGNORED
	var try_number = try_index
	try_index += 1
	var target = sentence.group_words(target_group)
	var chosen = _chosen_words()
	last_feedback = Feedback.NONE
	feedback_part = -1
	needed_words = 0 if selects_phrases(level) else target.size()
	if chosen == target:
		points += POINTS_BY_TRY[try_number]
		_sentence_done = true
		return Outcome.CORRECT
	_sentence_done = try_index >= TRY_LIMIT
	if chosen.is_empty():
		last_feedback = Feedback.NO_PHRASE if selects_phrases(level) else Feedback.NO_WORD
		return Outcome.WRONG
	if _sentence_done:
		last_feedback = Feedback.REVEAL_PHRASE if selects_phrases(level) else Feedback.REVEAL_WORDS
		feedback_part = sentence.group_parts[target_group]
		return Outcome.REVEALED
	if selects_phrases(level):
		last_feedback = Feedback.WRONG_FIRST if try_number == 0 else Feedback.WRONG_SECOND
		feedback_part = sentence.group_parts[sentence.word_groups[chosen[0]]]
	else:
		last_feedback = _word_feedback(chosen, target)
	return Outcome.WRONG

func story_earned() -> bool:
	return points >= TARGET_POINTS and sentence_index >= SENTENCE_COUNT - 1

func start_mystery() -> Array[int]:
	picture_order.assign(_story.get("pictures", []))
	for ii in range(picture_order.size() - 1, 0, -1):
		var jj = _rng.randi_range(0, ii)
		var held = picture_order[ii]
		picture_order[ii] = picture_order[jj]
		picture_order[jj] = held
	mystery_wrong = 0
	_mystery_open = not picture_order.is_empty()
	return picture_order

func choose_picture(position: int) -> MysteryOutcome:
	if not _mystery_open or position < -1 or position >= picture_order.size():
		return MysteryOutcome.IGNORED
	if position == -1:
		return MysteryOutcome.NO_PICTURE
	if picture_order[position] == int(_story.pictures[0]):
		_mystery_open = false
		return MysteryOutcome.CORRECT
	mystery_wrong += 1
	if mystery_wrong < MYSTERY_TRY_LIMIT:
		return MysteryOutcome.TRY_AGAIN
	_mystery_open = false
	return MysteryOutcome.ANSWERED

func pick_caption_variant() -> int:
	return _rng.randi_range(0, CAPTION_VARIANT_COUNT - 1)

func pick_praise() -> int:
	return _rng.randi_range(0, PRAISE_COUNT - 1)

func rare_praise() -> int:
	if not selects_phrases(level) or _rng.randi_range(0, RARE_PRAISE_ODDS - 1) != 0:
		return -1
	return _rng.randi_range(0, RARE_PRAISE_COUNT - 1)

func _draw_story_index() -> int:
	var drawn = _rng.randi_range(0, _stories.size() - 1)
	while _stories.size() > STORY_HISTORY_SIZE and _history.has(drawn):
		drawn = _rng.randi_range(0, _stories.size() - 1)
	return drawn

func _clear_sentence() -> void:
	sentence = null
	target_group = -1
	try_index = 0
	selected.clear()
	last_feedback = Feedback.NONE
	feedback_part = -1
	needed_words = 0
	_sentence_done = false

func _chosen_words() -> Array[int]:
	var chosen: Array[int] = []
	for ii in selected.size():
		if selected[ii]:
			chosen.append(ii)
	return chosen

func _word_feedback(chosen: Array[int], target: Array[int]) -> Feedback:
	var wrong_words = chosen.filter(func(word): return not target.has(word)).size()
	if wrong_words == 0:
		return Feedback.NEED_MANY
	if target.size() == 1:
		return Feedback.ONE_WORD_OTHER if wrong_words == 1 else Feedback.ONE_WORD_OTHERS
	return Feedback.MANY_WORDS_OTHER if wrong_words == 1 else Feedback.MANY_WORDS_OTHERS
