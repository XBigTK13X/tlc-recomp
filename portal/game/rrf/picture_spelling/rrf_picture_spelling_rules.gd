class_name RrfPictureSpellingRules
extends RefCounted

enum Verdict { USED, WRONG, RIGHT }

const WORD_SITE = "picture_spelling_word"
const ROW_SITE = "picture_spelling_row"
const PLATE_COUNT = 3
const EASY_CLASS = 1
const HARD_CLASS = 2
const GAP_MARK = "_"
const FIELD_WORDS = "words"
const FIELD_CLASS = "class"
const FIELD_QUESTIONS = "questions"
const FIELD_WORD = "word"
const FIELD_RIGHT = "right"
const FIELD_WRONG = "wrong"
const FIELD_WRONG_CLIPS = "wrong_clips"
const FIELD_WORD_CLIP = "word_clip"
const FIELD_PRAISE_CLIP = "praise_clip"
const FIELD_NEVER_DEALT = "never_dealt"
const FIELD_THRESHOLD = "solved_for_class_two"
const FIELD_ANSWER_WRONG = "answer_wrong"
const FIELD_ANSWER_RIGHT = "answer_right"
const FIELD_OPENING = "opening"
const FIELD_FIRST_LETTER = "first_letter"
const FIELD_LATER_LETTER = "later_letter"

var _table: Dictionary = {}
var _random_pick: RrfRandomPick = null
var _random: RandomNumberGenerator = null
var _word_number = 0
var _question: Dictionary = {}
var _letters: Array[String] = []
var _used: Array[bool] = []

static func create(table: Dictionary, random_pick: RrfRandomPick, random: RandomNumberGenerator) -> RrfPictureSpellingRules:
	var rules = RrfPictureSpellingRules.new()
	rules._table = table
	rules._random_pick = random_pick
	rules._random = random
	return rules

static func word_class(solved: int, threshold: int) -> int:
	return EASY_CLASS if solved < threshold else HARD_CLASS

func deal(solved: int) -> void:
	var words: Array = _table[FIELD_WORDS]
	var wanted = word_class(solved, int(_table[FIELD_THRESHOLD]))
	while true:
		_word_number = _random_pick.pick(WORD_SITE, words.size())
		if int(words[_word_number][FIELD_CLASS]) == wanted and _word_number != int(_table[FIELD_NEVER_DEALT]):
			break
	var questions: Array = words[_word_number][FIELD_QUESTIONS]
	_question = questions[_random_pick.pick(ROW_SITE, questions.size())]
	_letters.assign([_question[FIELD_RIGHT]] + _question[FIELD_WRONG])
	for ii in range(_letters.size() - 1, 0, -1):
		var other = _random.randi_range(0, ii)
		var held = _letters[ii]
		_letters[ii] = _letters[other]
		_letters[other] = held
	_used.assign([false, false, false])

func word_number() -> int:
	return _word_number

func word() -> String:
	return str(_question[FIELD_WORD])

func gap() -> int:
	return word().find(str(_question[FIELD_RIGHT]))

func letters() -> Array[String]:
	return _letters

func question_text() -> String:
	return _with_gap(GAP_MARK)

func text_with(plate: int) -> String:
	return _with_gap(_letters[plate])

func is_right(plate: int) -> bool:
	return _letters[plate] == str(_question[FIELD_RIGHT])

func is_used(plate: int) -> bool:
	return _used[plate]

func answer(plate: int) -> Verdict:
	if _used[plate]:
		return Verdict.USED
	_used[plate] = true
	return Verdict.RIGHT if is_right(plate) else Verdict.WRONG

func word_clip() -> String:
	return str(_table[FIELD_WORDS][_word_number][FIELD_WORD_CLIP])

func answer_clips(plate: int) -> Array[String]:
	var clips: Array[String] = []
	if is_right(plate):
		var right: Array = _table[FIELD_ANSWER_RIGHT]
		clips.assign([str(_table[FIELD_WORDS][_word_number][FIELD_PRAISE_CLIP]), str(right[0]), word_clip(), str(right[1])])
		return clips
	var wrong: Dictionary = _table[FIELD_ANSWER_WRONG]
	var around: Array = wrong[FIELD_FIRST_LETTER if gap() == 0 else FIELD_LATER_LETTER]
	var wrong_index = _question[FIELD_WRONG].find(_letters[plate])
	clips.assign([str(wrong[FIELD_OPENING]), str(_question[FIELD_WRONG_CLIPS][wrong_index]), str(around[0]), word_clip(), str(around[1])])
	return clips

func _with_gap(filler: String) -> String:
	var at = gap()
	return word().substr(0, at) + filler + word().substr(at + 1)
