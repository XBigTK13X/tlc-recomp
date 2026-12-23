class_name RrfMissingWordsRules
extends RefCounted

enum Verdict { REFUSED, RIGHT, WRONG_SENSE, WRONG_GRAMMAR }

const NOTHING = -1
const BLANK_COUNT = 2
const PICTURES_PER_STORY = 4
const ROUND_CLIP_COUNT = 8
const STORY_SITE = "missing_words_story"
const PRAISE_SITE = "missing_words_praise"
const SENSE_SITE = "missing_words_sense"
const GRAMMAR_SITE = "missing_words_grammar"
const RIGHT_LETTER = "X"
const SENSE_LETTER = "C"
const WORD_MARK = "word"
const FIELD_STORIES = "stories"
const FIELD_PHRASES = "phrases"
const FIELD_CHOICES = "choices"
const FIELD_BLANK = "blank"
const FIELD_CLIP = "clip"
const FIELD_OTHER_CLIP = "other_clip"
const FIELD_BEFORE_CLIP = "before_clip"
const FIELD_AFTER_CLIP = "after_clip"
const FIELD_WORD = "word"
const FIELD_VERDICTS = "verdicts"
const FIELD_MAIN_FOR = "main_for"
const FIELD_OWL_CLIP = "owl_clip"
const FIELD_TURN_TO_PLAYER = "turn_to_player"
const FIELD_TURN_BACK = "turn_back"
const FIELD_PRAISE = "praise"
const FIELD_WRONG_OPENING = "wrong_opening"
const FIELD_WRONG_SENSE = "wrong_sense"
const FIELD_WRONG_GRAMMAR = "wrong_grammar"
const FIELD_STORY_FINISHED = "story_finished"
const FIELD_GAP_SOUND = "gap_sound"

var _table: Dictionary = {}
var _random_pick: RrfRandomPick = null
var _random: RandomNumberGenerator = null
var _level = 1
var _story = 0
var _page = 0
var _choices: Array[Dictionary] = []
var _carried = NOTHING
var _placed: Array[int] = [NOTHING, NOTHING]

static func create(table: Dictionary, random_pick: RrfRandomPick, random: RandomNumberGenerator) -> RrfMissingWordsRules:
	var rules = RrfMissingWordsRules.new()
	rules._table = table
	rules._random_pick = random_pick
	rules._random = random
	return rules

func deal_story(level: int) -> void:
	_level = level
	_story = _random_pick.pick(STORY_SITE, _table[FIELD_STORIES].size())
	_page = 0
	_deal_page()

func story() -> int:
	return _story

func page() -> int:
	return _page

func picture_frame() -> int:
	return _story * PICTURES_PER_STORY + _page

func next_page() -> bool:
	if _page >= _table[FIELD_STORIES][_story].size() - 1:
		return true
	_page += 1
	_deal_page()
	return false

func choices() -> Array[Dictionary]:
	return _choices

func phrases() -> Array:
	return _page_table()[FIELD_PHRASES]

func is_listed(word: int) -> bool:
	return word >= 0 and word < _choices.size() and word != _carried and not _placed.has(word)

func carried() -> int:
	return _carried

func placed(blank: int) -> int:
	return _placed[blank]

func pick_up(word: int) -> bool:
	if _carried != NOTHING or not is_listed(word):
		return false
	_carried = word
	return true

func take(blank: int) -> bool:
	if _carried != NOTHING or _placed[blank] == NOTHING:
		return false
	_carried = _placed[blank]
	_placed[blank] = NOTHING
	return true

func put_back() -> bool:
	if _carried == NOTHING:
		return false
	_carried = NOTHING
	return true

func place(blank: int) -> Verdict:
	if _carried == NOTHING or _placed[blank] != NOTHING:
		return Verdict.REFUSED
	_placed[blank] = _carried
	_carried = NOTHING
	return _judge(_placed[blank], blank)

func settle() -> bool:
	var right_count = 0
	for blank in BLANK_COUNT:
		if _placed[blank] == NOTHING:
			continue
		if _judge(_placed[blank], blank) == Verdict.RIGHT:
			right_count += 1
		else:
			_placed[blank] = NOTHING
	return right_count == BLANK_COUNT

func verdict_clips(verdict: Verdict, word: int) -> Array[String]:
	match verdict:
		Verdict.RIGHT:
			var praise: Array = _table[FIELD_PRAISE]
			return _spoken([praise[_random_pick.pick(PRAISE_SITE, praise.size())]])
		Verdict.WRONG_SENSE:
			return _wrong_clips(FIELD_WRONG_SENSE, SENSE_SITE, word)
		Verdict.WRONG_GRAMMAR:
			return _wrong_clips(FIELD_WRONG_GRAMMAR, GRAMMAR_SITE, word)
	return []

func phrase_clips(phrase: int) -> Array[String]:
	var entry: Dictionary = phrases()[phrase]
	var blank = int(entry[FIELD_BLANK])
	if blank == NOTHING:
		return _spoken([entry[FIELD_CLIP]])
	var word = _placed[blank]
	if word != NOTHING and int(_choices[word][FIELD_MAIN_FOR]) == blank:
		return _spoken([entry[FIELD_CLIP]])
	if word != NOTHING and _judge(word, blank) == Verdict.RIGHT:
		return _spoken([entry[FIELD_OTHER_CLIP]])
	return _spoken([entry[FIELD_BEFORE_CLIP], _table[FIELD_GAP_SOUND], entry[FIELD_AFTER_CLIP]])

func finished_clips(rounds: int) -> Array[String]:
	var finished: Array = _table[FIELD_STORY_FINISHED]
	var clip = finished[clampi(rounds, 1, ROUND_CLIP_COUNT) - 1]
	return _spoken([_table[FIELD_TURN_TO_PLAYER], clip, _table[FIELD_TURN_BACK]])

func _page_table() -> Dictionary:
	return _table[FIELD_STORIES][_story][_page][_level - 1]

func _deal_page() -> void:
	_choices.assign(_page_table()[FIELD_CHOICES])
	for ii in range(_choices.size() - 1, 0, -1):
		var other = _random.randi_range(0, ii)
		var held = _choices[ii]
		_choices[ii] = _choices[other]
		_choices[other] = held
	_carried = NOTHING
	_placed.fill(NOTHING)

func _judge(word: int, blank: int) -> Verdict:
	var letter: String = _choices[word][FIELD_VERDICTS][blank]
	if letter == RIGHT_LETTER:
		return Verdict.RIGHT
	if letter == SENSE_LETTER:
		return Verdict.WRONG_SENSE
	return Verdict.WRONG_GRAMMAR

func _wrong_clips(field: String, site: String, word: int) -> Array[String]:
	var variants: Array = _table[field]
	var clips: Array = [_table[FIELD_TURN_TO_PLAYER], _table[FIELD_WRONG_OPENING], _table[FIELD_TURN_BACK]]
	for part in variants[_random_pick.pick(site, variants.size())]:
		clips.append(_choices[word][FIELD_OWL_CLIP] if part == WORD_MARK else part)
	return _spoken(clips)

func _spoken(clips: Array) -> Array[String]:
	var spoken: Array[String] = []
	spoken.assign(clips.filter(func(clip): return clip != ""))
	return spoken
