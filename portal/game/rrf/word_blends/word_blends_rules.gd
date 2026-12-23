class_name RrfWordBlendsRules
extends RefCounted

enum Verdict { REFUSED, RIGHT, WRONG }

const NOTHING = -1
const PLACE_COUNT = 3
const WORDS_PER_ROUND = 4
const RIGHT_CHOICE = 0
const SPEECH_CLIP = 1
const OWL = "owl"
const WORD_MARK = "word"
const CHOICE_MARK = "choice"
const GROUP_SITE = "word_blends_group"
const PLACE_SITE = "word_blends_place"
const PRAISE_SITE = "word_blends_praise"
const WRONG_SITE = "word_blends_wrong"
const REWARD_SITE = "word_blends_reward"
const FIELD_BLENDS = "blends"
const FIELD_BLEND = "blend"
const FIELD_WORDS = "words"
const FIELD_BEFORE = "before"
const FIELD_AFTER = "after"
const FIELD_CLIP = "clip"
const FIELD_CHOICES = "choices"
const FIELD_QUESTIONS = "questions"
const FIELD_PRAISE = "praise"
const FIELD_TURN = "turn"
const FIELD_CLIPS = "clips"
const FIELD_TURN_BACK = "turn_back"
const FIELD_WRONG_ANSWERS = "wrong_answers"
const FIELD_REWARDS = "rewards"
const FIELD_LETTER = "letter"
const FIELD_IS_BLEND = "is_blend"

var _table: Dictionary = {}
var _random_pick: RrfRandomPick = null
var _random: RandomNumberGenerator = null
var _level = 1
var _explained_level = NOTHING
var _word: Dictionary = {}
var _order: Array[int] = [0, 1, 2]
var _open: Array[bool] = [false, false, false]
var _chosen = NOTHING
var _question = 0

static func create(table: Dictionary, random_pick: RrfRandomPick, random: RandomNumberGenerator) -> RrfWordBlendsRules:
	var rules = RrfWordBlendsRules.new()
	rules._table = table
	rules._random_pick = random_pick
	rules._random = random
	return rules

func deal(level: int) -> void:
	_level = level
	var groups: Array = _table[FIELD_WORDS][level - 1]
	var group = _random_pick.pick(GROUP_SITE, groups.size())
	var place = _random_pick.pick(PLACE_SITE, PLACE_COUNT)
	var words: Array = groups[group]
	_word = words[_random.randi_range(0, words.size() - 1)]
	_order.assign(range(PLACE_COUNT))
	_order[RIGHT_CHOICE] = place
	_order[place] = RIGHT_CHOICE
	_open.fill(true)
	_chosen = NOTHING

func word() -> Dictionary:
	return _word

func blend_at(place: int) -> int:
	return int(_choice_at(place)[FIELD_BLEND])

func answer_place() -> int:
	return _order.find(RIGHT_CHOICE)

func is_open(place: int) -> bool:
	return _open[place]

func choose(place: int) -> Verdict:
	if _chosen != NOTHING or not _open[place]:
		return Verdict.REFUSED
	_chosen = place
	_open[place] = false
	return Verdict.RIGHT if place == answer_place() else Verdict.WRONG

func chosen() -> int:
	return _chosen

func letters() -> Array[Dictionary]:
	var spelled: Array[Dictionary] = []
	if _chosen == NOTHING:
		return spelled
	var blend: String = _table[FIELD_BLENDS][blend_at(_chosen)][FIELD_BLEND]
	_spell(spelled, _word[FIELD_BEFORE], false)
	_spell(spelled, blend, true)
	_spell(spelled, _word[FIELD_AFTER], false)
	return spelled

func settle() -> void:
	_chosen = NOTHING

func question() -> int:
	return _question

func finish_word() -> bool:
	_question = (_question + 1) % WORDS_PER_ROUND
	return _question == 0

func reward_index(rounds_before: int) -> int:
	var reward_count: int = _table[FIELD_REWARDS].size()
	if rounds_before < reward_count:
		return rounds_before
	return _random_pick.pick(REWARD_SITE, reward_count)

func needs_explanation(level: int) -> bool:
	return level != _explained_level

func explained(level: int) -> void:
	_explained_level = level

func asking_speech() -> Array:
	return [[OWL, _table[FIELD_QUESTIONS][_question]], [OWL, WORD_MARK]]

func answer_speech(verdict: Verdict) -> Array:
	match verdict:
		Verdict.RIGHT:
			var praise: Dictionary = _table[FIELD_PRAISE]
			var clips: Array = praise[FIELD_CLIPS]
			var praised = clips[_random_pick.pick(PRAISE_SITE, clips.size())]
			return [[OWL, praise[FIELD_TURN]], [OWL, praised], [OWL, praise[FIELD_TURN_BACK]]]
		Verdict.WRONG:
			var speeches: Array = _table[FIELD_WRONG_ANSWERS][_level - 1]
			return speeches[_random_pick.pick(WRONG_SITE, speeches.size())].duplicate(true)
	return []

func resolve(speech: Array) -> Array:
	var resolved: Array = speech.duplicate(true)
	for line in resolved:
		if line[SPEECH_CLIP] == WORD_MARK:
			line[SPEECH_CLIP] = _word[FIELD_CLIP]
		elif line[SPEECH_CLIP] == CHOICE_MARK and _chosen != NOTHING:
			line[SPEECH_CLIP] = _choice_at(_chosen)[FIELD_CLIP]
	return resolved

func _choice_at(place: int) -> Dictionary:
	return _word[FIELD_CHOICES][_order[place]]

func _spell(spelled: Array[Dictionary], part: String, is_blend: bool) -> void:
	for letter in part:
		spelled.append({FIELD_LETTER: letter, FIELD_IS_BLEND: is_blend})
