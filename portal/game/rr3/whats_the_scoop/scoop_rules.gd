class_name Rr3ScoopRules
extends RefCounted

const DESK_COUNT = 4
const ROUND_POINTS = 10
const METER_PIECES = 10
const ROUNDS_PER_DEADLINE = 7
const TRY_LIMIT = 3
const POINTS_BY_WRONG_COUNT = [2, 2, 1]
const PART_COUNTS = [4, 4, 5, 6]
const HISTORY_SIZE = 35
const HISTORY_MIN_LIST = 36
const TOKEN_SLIDE_SLOTS = 8
const MOVIE_VARIANT_COUNT = 6
const RIGHT_VOICE_VARIANT_COUNT = 4
const DEADLINE_VARIANT_OFFSET = 3
const SHIFTED_MOVIE_VARIANTS = [1, 2, 4]

enum Outcome { IGNORED, CORRECT, WRONG, REVEALED }
enum Feedback { NONE, NOT_IN_PART, BELONGS_TO_PART, NAMES_PART }
enum Clip { OPENING_NO, OPENING_SORRY, PHRASE, PART_VOICE, PART_IS, PART_END }

var level: int = 0
var desk_parts: Array[int] = []
var phrase: Rr3ScoopPhrase = null
var wrong_count: int = 0
var points: int = 0
var selected_desk: int = 0
var last_points: int = 0
var last_feedback: Feedback = Feedback.NONE
var feedback_part_index: int = -1
var history: Array[int] = []

var _words: Rr3Words
var _rng: RandomNumberGenerator
var _part_names: Array = []
var _phrase_lists: Array = []

static func create(start_level: int, words: Rr3Words, rng: RandomNumberGenerator) -> Rr3ScoopRules:
	var rules = Rr3ScoopRules.new()
	rules.level = clampi(start_level, 0, PART_COUNTS.size() - 1)
	rules._words = words
	rules._rng = rng
	rules._part_names = words.scoop_parts(rules.level)
	for part_index in PART_COUNTS[rules.level]:
		rules._phrase_lists.append(words.scoop_phrases(rules.level, part_index))
	rules.history.resize(HISTORY_SIZE)
	rules.history.fill(-1)
	return rules

static func next_level(current_level: int) -> int:
	return mini(current_level + 1, PART_COUNTS.size() - 1)

static func complete_round(rounds: int) -> int:
	return rounds + 1

static func deadline_due(rounds: int) -> bool:
	return rounds >= ROUNDS_PER_DEADLINE

static func intro_variant_range(current_level: int) -> Vector2i:
	return Vector2i(1, current_level + 2)

static func deadline_variants(old_level: int) -> Array[int]:
	var variants: Array[int] = []
	if old_level < PART_COUNTS.size() - 1:
		variants.append(old_level + DEADLINE_VARIANT_OFFSET)
	else:
		for variant in MOVIE_VARIANT_COUNT:
			variants.append(variant)
	return variants

static func movie_sound_base_is_shifted(variant: int) -> bool:
	return variant in SHIFTED_MOVIE_VARIANTS

static func token_slide_ticks(rounds_after: int) -> int:
	return TOKEN_SLIDE_SLOTS - rounds_after

func new_round() -> Array[int]:
	var parts: Array[int] = []
	for part_index in PART_COUNTS[level]:
		parts.append(part_index)
	desk_parts.clear()
	for desk in DESK_COUNT:
		desk_parts.append(parts.pop_at(_rng.randi_range(0, parts.size() - 1)))
	phrase = null
	wrong_count = 0
	points = 0
	selected_desk = 0
	_clear_answer()
	return desk_parts.duplicate()

func next_phrase() -> Rr3ScoopPhrase:
	phrase = null
	wrong_count = 0
	_clear_answer()
	if desk_parts.is_empty():
		return null
	var desk = _rng.randi_range(0, DESK_COUNT - 1)
	var part_index = desk_parts[desk]
	var records: Array = _phrase_lists[part_index]
	if records.is_empty():
		return null
	var phrase_index = _draw_phrase_index(records.size())
	history.pop_front()
	history.append(phrase_index)
	phrase = Rr3ScoopPhrase.new()
	phrase.desk = desk
	phrase.part_index = part_index
	phrase.part = str(_part_names[part_index])
	phrase.phrase_index = phrase_index
	phrase.text = records[phrase_index].text
	phrase.sound_id = records[phrase_index].sound_id
	return phrase

func choose(desk: int) -> Outcome:
	if phrase == null or desk < 0 or desk >= DESK_COUNT:
		return Outcome.IGNORED
	selected_desk = desk
	_clear_answer()
	if desk == phrase.desk:
		last_points = POINTS_BY_WRONG_COUNT[wrong_count]
		points += last_points
		phrase = null
		return Outcome.CORRECT
	wrong_count += 1
	if wrong_count == 1:
		last_feedback = Feedback.NOT_IN_PART
		feedback_part_index = desk_parts[desk]
		return Outcome.WRONG
	feedback_part_index = phrase.part_index
	if wrong_count < TRY_LIMIT:
		last_feedback = Feedback.BELONGS_TO_PART
		return Outcome.WRONG
	last_feedback = Feedback.NAMES_PART
	selected_desk = phrase.desk
	phrase = null
	return Outcome.REVEALED

func choose_selected() -> Outcome:
	return choose(selected_desk)

func move_selection(step: int) -> int:
	selected_desk = posmod(selected_desk + step, DESK_COUNT)
	return selected_desk

func round_complete() -> bool:
	return points >= ROUND_POINTS

func meter_count() -> int:
	return mini(points, METER_PIECES)

func feedback_clips(feedback: Feedback) -> Array[Clip]:
	var clips: Array[Clip] = []
	match feedback:
		Feedback.NOT_IN_PART:
			clips.assign([Clip.OPENING_NO, Clip.PHRASE, Clip.PART_VOICE])
		Feedback.BELONGS_TO_PART:
			clips.assign([Clip.OPENING_SORRY, Clip.PHRASE, Clip.PART_VOICE])
		Feedback.NAMES_PART:
			clips.assign([Clip.OPENING_NO, Clip.PHRASE, Clip.PART_IS, Clip.PART_VOICE, Clip.PART_END])
	return clips

func pick_story() -> int:
	var stories = _words.scoop_stories(level)
	if stories.is_empty():
		return 0
	return stories[_rng.randi_range(0, stories.size() - 1)].text_id

func right_voice_variant() -> int:
	return _rng.randi_range(0, RIGHT_VOICE_VARIANT_COUNT - 1)

func pick_intro_variant() -> int:
	var variants = intro_variant_range(level)
	return _rng.randi_range(variants.x, variants.y)

func _draw_phrase_index(list_size: int) -> int:
	if list_size < HISTORY_MIN_LIST:
		return _rng.randi_range(0, list_size - 1)
	var allowed: Array = range(list_size).filter(func(index): return not history.has(index))
	return allowed[_rng.randi_range(0, allowed.size() - 1)]

func _clear_answer() -> void:
	last_points = 0
	last_feedback = Feedback.NONE
	feedback_part_index = -1
