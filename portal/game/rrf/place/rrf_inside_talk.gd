class_name RrfInsideTalk
extends RefCounted

enum Greeting { FIRST_VISIT, ARRIVAL, RETURN }

const FIELD_FIRST_VISIT = "first_visit"
const FIELD_ARRIVALS = "arrivals"
const FIELD_ARRIVALS_DONE = "arrivals_done"
const FIELD_RETURNS = "returns"
const FIELD_RETURNS_DONE = "returns_done"
const FIELD_HINTS = "hints"
const FIELD_IDLE = "idle"
const FIELD_FAREWELL = "farewell"
const FIELD_ENTRIES = "entries"
const FIELD_SPEAKER = "speaker"
const FIELD_CLIP = "clip"
const FIELD_BESIDE = "beside"
const ARRIVAL_SITE = "inside_arrival_"
const RETURN_SITE = "inside_return_"
const HINT_SITE = "inside_hint_"
const IDLE_SITE = "inside_idle_"

var characters: Dictionary = {}
var main_queue: RrfClipQueue = null
var beside_queue: RrfClipQueue = null
var lines: Array = []
var _screen: RrfScreen = null
var _place: RrfInsidePlace = null
var _table: Dictionary = {}

static func create(screen: RrfScreen, place: RrfInsidePlace, sounds: TlcSoundPool) -> RrfInsideTalk:
	var talk = RrfInsideTalk.new()
	talk._screen = screen
	talk._place = place
	talk._table = place.table(screen)
	for character_name in place.characters:
		var data: Dictionary = place.characters[character_name]
		var sheet = RrfCharacterSheet.from_pack(screen.stage.pack, data[RrfInsidePlace.FIELD_SHEET])
		talk.characters[character_name] = RrfCharacter.create(screen, sheet, data[RrfInsidePlace.FIELD_LAYER])
	talk.main_queue = RrfClipQueue.create(screen, sounds)
	talk.beside_queue = RrfClipQueue.create(screen, sounds)
	return talk

func table() -> Dictionary:
	return _table

func pose_for_arrival(from_outside: bool, is_first_visit: bool) -> void:
	for character_name in characters:
		var data: Dictionary = _place.characters[character_name]
		if from_outside and character_name == _place.rabbit_name:
			characters[character_name].hide()
		else:
			characters[character_name].rest(data[RrfInsidePlace.FIELD_FIRST_VISIT_POSE if is_first_visit else RrfInsidePlace.FIELD_REST_POSE])

func greet(greeting: Greeting, everything_done: bool) -> void:
	match greeting:
		Greeting.FIRST_VISIT:
			say(_table[FIELD_FIRST_VISIT])
		Greeting.ARRIVAL:
			say(_table[FIELD_ARRIVALS_DONE] if everything_done else _variant(ARRIVAL_SITE, _table[FIELD_ARRIVALS]))
		Greeting.RETURN:
			say(_table[FIELD_RETURNS_DONE] if everything_done else _variant(RETURN_SITE, _table[FIELD_RETURNS]))

func hint(character_name: String) -> void:
	say(_variant(HINT_SITE + character_name, _table[FIELD_HINTS][character_name]))

func idle_hint() -> void:
	var choices: Array = _table[FIELD_IDLE]
	var index = _screen.pick(IDLE_SITE + _place.place, choices.size())
	say(_variant(IDLE_SITE + _place.place + str(index), choices[index]))

func farewell() -> void:
	say(_table[FIELD_FAREWELL])

func entry_lines(activity: String) -> Array:
	return _table[FIELD_ENTRIES].get(activity, [])

func say(speech: Array) -> void:
	lines = speech
	main_queue.clear()
	for line in speech:
		var clip = _screen.module.clips().clip(str(line[FIELD_CLIP]))
		var character: RrfCharacter = characters[line[FIELD_SPEAKER]]
		if line.get(FIELD_BESIDE, false):
			main_queue.add_action(RrfQueueAction.create(_say_beside.bind(clip, character)))
		else:
			main_queue.add_clip(clip, character)
	main_queue.start_next()

func is_speaking() -> bool:
	return main_queue.is_busy()

func tick() -> void:
	beside_queue.tick()
	main_queue.tick()
	if not main_queue.is_busy():
		for character in characters.values():
			character.tick(_screen.module.random_pick)

func settle(was_cut: bool) -> void:
	main_queue.clear()
	if was_cut and _place.clears_beside_on_input:
		beside_queue.clear()
	for character_name in characters:
		characters[character_name].rest(_place.characters[character_name][RrfInsidePlace.FIELD_REST_POSE])

func drop_current() -> void:
	main_queue.drop_current()
	main_queue.start_next()

func hide_rabbit() -> void:
	characters[_place.rabbit_name].hide()

func clear() -> void:
	main_queue.clear()
	beside_queue.clear()

func _say_beside(clip: RrfClip, character: RrfCharacter) -> void:
	beside_queue.add_clip(clip, character)
	beside_queue.start_next()

func _variant(site: String, variants: Array) -> Array:
	if variants.size() == 1:
		return variants[0]
	return variants[_screen.pick(site, variants.size())]
