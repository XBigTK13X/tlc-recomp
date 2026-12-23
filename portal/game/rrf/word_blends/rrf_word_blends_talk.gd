class_name RrfWordBlendsTalk
extends RefCounted

const REST_POSE = 0
const HELPER = "helper"
const FIELD_EXPLANATIONS = "explanations"
const FIELD_HINTS = "hints"
const FIELD_TURNS = "turns"
const FIELD_PRAISE = "praise"
const FIELD_SECOND = "second"
const FIELD_FIRST_VISIT = "first_visit"
const FIELD_GREETINGS = "greetings"
const FIELD_IDLE = "idle"
const FIELD_BEFORE = "before"
const FIELD_AFTER = "after"
const GREETING_SITE = "word_blends_greeting"
const IDLE_SITE = "word_blends_idle"
const EXPLANATION_SITE = "word_blends_explanation"
const SECOND_PRAISE_SITE = "word_blends_second_praise"

var owl: RrfCharacter = null
var helper: RrfCharacter = null
var queue: RrfClipQueue = null
var carry: RrfWordBlendsCarry = null
var requested: Array[String] = []
var _screen: RrfScreen = null
var _table: Dictionary = {}
var _rules: RrfWordBlendsRules = null

static func create(screen: RrfScreen, table: Dictionary, rules: RrfWordBlendsRules, board: RrfWordBlendsBoard, sounds: TlcSoundPool) -> RrfWordBlendsTalk:
	var talk = RrfWordBlendsTalk.new()
	talk._screen = screen
	talk._table = table
	talk._rules = rules
	talk.owl = _character(screen, RrfAssets.WORD_BLENDS_OWL_SHEET, RrfAssets.WORD_BLENDS_OWL_LAYER)
	talk.helper = _character(screen, RrfAssets.WORD_BLENDS_HELPER_SHEET, RrfAssets.WORD_BLENDS_HELPER_LAYER)
	talk.queue = RrfClipQueue.create(screen, sounds)
	talk.carry = RrfWordBlendsCarry.create(screen, table, board, talk.helper, sounds)
	return talk

static func _character(screen: RrfScreen, sheet_key: String, layer: int) -> RrfCharacter:
	var character = RrfCharacter.create(screen, RrfCharacterSheet.from_pack(screen.stage.pack, sheet_key), layer)
	character.rest(REST_POSE)
	return character

func say_greeting(is_first: bool, level: int) -> void:
	if is_first:
		_add_speech(_table[FIELD_FIRST_VISIT][level - 1])
	else:
		var greetings: Array = _table[FIELD_GREETINGS]
		_add_speech(greetings[_screen.pick(GREETING_SITE, greetings.size())])
	queue.start_next()

func say_idle(level: int) -> void:
	var speeches: Array = _table[FIELD_IDLE][level - 1]
	_add_speech(speeches[_screen.pick(IDLE_SITE, speeches.size())])
	queue.start_next()

func say_reward(entry: Dictionary, actor: TlcActor) -> void:
	_add_speech(entry[FIELD_BEFORE])
	queue.add_actor_animation(actor, actor.sheet, false)
	_add_speech(entry[FIELD_AFTER])
	queue.start_next()

func say_sounds(keys: Array) -> void:
	for key in keys:
		_add(str(key), null)
	queue.start_next()

func say_asking(level: int) -> void:
	if _rules.needs_explanation(level):
		_add_explanation(level)
		_rules.explained(level)
	_add_speech(_rules.asking_speech())
	queue.start_next()

func say_explanation(level: int) -> void:
	_add_explanation(level)
	queue.start_next()

func say_hint(level: int) -> void:
	_add_speech(_table[FIELD_HINTS][level - 1])
	queue.start_next()

func say_answer(verdict: RrfWordBlendsRules.Verdict) -> void:
	var place = _rules.chosen()
	_add(str(_table[FIELD_TURNS][place]), helper)
	queue.add_action(carry.carry_action(place))
	_add_speech([[HELPER, RrfWordBlendsRules.CHOICE_MARK]])
	_add_speech(_rules.answer_speech(verdict))
	queue.add_action(carry.verdict_action(place, verdict))
	if verdict == RrfWordBlendsRules.Verdict.RIGHT:
		var second: Array = _table[FIELD_PRAISE][FIELD_SECOND]
		_add(str(second[_screen.pick(SECOND_PRAISE_SITE, second.size())]), helper)
	queue.start_next()

func is_speaking() -> bool:
	return queue.is_busy()

func tick() -> void:
	queue.tick()
	if not queue.is_busy():
		owl.tick(_screen.module.random_pick)
		helper.tick(_screen.module.random_pick)

func rest() -> void:
	clear()
	owl.rest(REST_POSE)
	helper.rest(REST_POSE)

func clear() -> void:
	queue.clear()
	requested.clear()

func _add_explanation(level: int) -> void:
	var speeches: Array = _table[FIELD_EXPLANATIONS][level - 1]
	_add_speech(speeches[_screen.pick(EXPLANATION_SITE, speeches.size())])

func _add_speech(speech: Array) -> void:
	for line in _rules.resolve(speech):
		var speaker = owl if line[0] == RrfWordBlendsRules.OWL else helper
		_add(str(line[RrfWordBlendsRules.SPEECH_CLIP]), speaker)

func _add(key: String, character: RrfCharacter) -> void:
	requested.append(key)
	queue.add_clip(_screen.module.clips().clip(key), character)
