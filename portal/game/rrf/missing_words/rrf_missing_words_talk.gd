class_name RrfMissingWordsTalk
extends RefCounted

const OWL_REST_POSE = 0
const FIELD_EXPLANATION = "explanation"
const FIELD_FIRST_VISIT = "first_visit"
const FIELD_GREETINGS = "greetings"
const FIELD_GREETING_SOUNDS = "greeting_sounds"
const FIELD_IDLE = "idle"
const GREETING_SITE = "missing_words_greeting"
const GREETING_SOUND_SITE = "missing_words_greeting_sound"
const IDLE_SITE = "missing_words_idle"

var owl: RrfCharacter = null
var queue: RrfClipQueue = null
var requested: Array[String] = []
var _screen: RrfScreen = null
var _rules: RrfMissingWordsRules = null
var _page: RrfMissingWordsPage = null
var _table: Dictionary = {}

static func create(screen: RrfScreen, table: Dictionary, rules: RrfMissingWordsRules, page: RrfMissingWordsPage, sounds: TlcSoundPool) -> RrfMissingWordsTalk:
	var talk = RrfMissingWordsTalk.new()
	talk._screen = screen
	talk._table = table
	talk._rules = rules
	talk._page = page
	var sheet = RrfCharacterSheet.from_pack(screen.stage.pack, RrfAssets.MISSING_WORDS_OWL_SHEET)
	talk.owl = RrfCharacter.create(screen, sheet, RrfAssets.MISSING_WORDS_OWL_LAYER)
	talk.owl.rest(OWL_REST_POSE)
	talk.queue = RrfClipQueue.create(screen, sounds)
	return talk

func say_word(word: int) -> void:
	var clip = str(_rules.choices()[word][RrfMissingWordsRules.FIELD_CLIP])
	if clip != "":
		_add(clip, null)
		queue.start_next()

func say_verdict(verdict: RrfMissingWordsRules.Verdict, word: int) -> void:
	for clip in _rules.verdict_clips(verdict, word):
		_add(clip, owl)
	queue.start_next()

func say_phrase(phrase: int) -> void:
	_add_phrase(phrase)
	_add_highlight(RrfMissingWordsRules.NOTHING)
	queue.start_next()

func say_reading() -> void:
	for phrase in _rules.phrases().size():
		_add_phrase(phrase)
	_add_highlight(RrfMissingWordsRules.NOTHING)
	queue.start_next()

func say_explanation() -> void:
	_say_turned(_table[FIELD_EXPLANATION])

func say_greeting(is_first: bool) -> void:
	if is_first:
		_say_turned(_table[FIELD_FIRST_VISIT])
		return
	var greetings: Array = _table[FIELD_GREETINGS]
	var sounds: Array = _table[FIELD_GREETING_SOUNDS]
	_add(str(_table[RrfMissingWordsRules.FIELD_TURN_TO_PLAYER]), owl)
	_add(str(greetings[_screen.pick(GREETING_SITE, greetings.size())]), owl)
	_add(str(sounds[_screen.pick(GREETING_SOUND_SITE, sounds.size())]), null)
	_add(str(_table[RrfMissingWordsRules.FIELD_TURN_BACK]), owl)
	queue.start_next()

func say_idle() -> void:
	var lines: Array = _table[FIELD_IDLE]
	_say_turned([lines[_screen.pick(IDLE_SITE, lines.size())]])

func say_story(rounds: int) -> void:
	for clip in _rules.finished_clips(rounds):
		_add(clip, owl)
	queue.start_next()

func say_sounds(keys: Array) -> void:
	for key in keys:
		_add(str(key), null)
	queue.start_next()

func is_speaking() -> bool:
	return queue.is_busy()

func tick() -> void:
	queue.tick()
	if not queue.is_busy():
		owl.tick(_screen.module.random_pick)

func rest() -> void:
	clear()
	owl.rest(OWL_REST_POSE)
	if _page.highlighted != RrfMissingWordsRules.NOTHING:
		_page.show(RrfMissingWordsRules.NOTHING)

func clear() -> void:
	queue.clear()
	requested.clear()

func _say_turned(clips: Array) -> void:
	for clip in [_table[RrfMissingWordsRules.FIELD_TURN_TO_PLAYER]] + clips + [_table[RrfMissingWordsRules.FIELD_TURN_BACK]]:
		_add(str(clip), owl)
	queue.start_next()

func drop_current() -> void:
	queue.drop_current()

func _add_phrase(phrase: int) -> void:
	_add_highlight(phrase)
	for clip in _rules.phrase_clips(phrase):
		_add(clip, null)

func _add_highlight(phrase: int) -> void:
	queue.add_action(RrfQueueAction.create(_page.show.bind(phrase)))

func _add(key: String, character: RrfCharacter) -> void:
	requested.append(key)
	queue.add_clip(_screen.module.clips().clip(key), character)
