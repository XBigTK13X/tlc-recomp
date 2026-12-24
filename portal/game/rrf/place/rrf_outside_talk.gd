class_name RrfOutsideTalk
extends RefCounted

const FIELD_FIRST_VISIT = "first_visit"
const FIELD_FIRST_VISIT_QUESTION = "first_visit_question"
const FIELD_GREETINGS = "greetings"
const FIELD_HINTS = "hints"
const FIELD_FAREWELL = "farewell"
const FIELD_SPEAKER = "speaker"
const FIELD_CLIP = "clip"
const GREETING_SITE = "outside_greeting_"
const HINT_SITE = "outside_hint_"
const FAREWELL_SITE = "outside_farewell_"

var characters: Dictionary = {}
var actors: Dictionary = {}
var queue: RrfClipQueue = null
var lines: Array = []
var question: Array = []
var _screen: RrfScreen = null
var _place: RrfOutsidePlace = null
var _table: Dictionary = {}

static func create(screen: RrfScreen, place: RrfOutsidePlace, sounds: TlcSoundPool) -> RrfOutsideTalk:
	var talk = RrfOutsideTalk.new()
	talk._screen = screen
	talk._place = place
	talk._table = place.table(screen)
	for speaker_name in place.speakers:
		var data: Dictionary = place.speakers[speaker_name]
		if data[RrfOutsidePlace.FIELD_KIND] == RrfOutsidePlace.KIND_CHARACTER:
			var sheet = RrfCharacterSheet.from_pack(screen.stage.pack, data[RrfOutsidePlace.FIELD_SHEET])
			talk.characters[speaker_name] = RrfCharacter.create(screen, sheet, data[RrfOutsidePlace.FIELD_LAYER])
		else:
			talk.actors[speaker_name] = screen.create_actor(data[RrfOutsidePlace.FIELD_SHEET], data[RrfOutsidePlace.FIELD_LAYER])
	talk.queue = RrfClipQueue.create(screen, sounds)
	talk.pose_for_arrival()
	return talk

func table() -> Dictionary:
	return _table

func has_speaker(speaker_name: String) -> bool:
	return _place.speakers.has(speaker_name)

func pose_for_arrival() -> void:
	for speaker_name in _place.speakers:
		if _place.speakers[speaker_name].get(RrfOutsidePlace.FIELD_STARTS_HIDDEN, false):
			_hide(speaker_name)
		else:
			_rest_speaker(speaker_name)

func greet(is_first_visit: bool) -> void:
	if is_first_visit:
		question = _table[FIELD_FIRST_VISIT_QUESTION]
		say(_table[FIELD_FIRST_VISIT])
		return
	question = _variant(GREETING_SITE + _place.place, _table[FIELD_GREETINGS])
	say(question)

func has_hint(speaker_name: String) -> bool:
	return _table[FIELD_HINTS].has(speaker_name)

func hint_lines(speaker_name: String) -> Array:
	return _variant(HINT_SITE + _place.place + speaker_name, _table[FIELD_HINTS][speaker_name])

func farewell() -> void:
	say(_variant(FAREWELL_SITE + _place.place, _table[FIELD_FAREWELL]))

func say(speech: Array) -> void:
	lines = speech
	queue.clear()
	for line in speech:
		var clip = _screen.module.clips().clip(str(line[FIELD_CLIP]))
		var speaker_name = str(line[FIELD_SPEAKER])
		if speaker_name == "":
			queue.add_clip(clip)
		elif characters.has(speaker_name):
			queue.add_clip(clip, characters[speaker_name])
		else:
			queue.add_sheet_clip(clip, actors[speaker_name].sheet, RrfAssets.OUTSIDE_VOICE_LAYER)
	queue.start_next()

func is_speaking() -> bool:
	return queue.is_busy()

func tick() -> void:
	queue.tick()
	var is_quiet = not queue.is_busy()
	for speaker_name in characters:
		if is_quiet or _place.speakers[speaker_name].get(RrfOutsidePlace.FIELD_BLINKS_WHILE_SPEAKING, false):
			characters[speaker_name].tick(_screen.module.random_pick)

func rest() -> void:
	queue.clear()
	for speaker_name in _place.speakers:
		if _place.speakers[speaker_name].get(RrfOutsidePlace.FIELD_STARTS_HIDDEN, false) and characters.has(speaker_name) and characters[speaker_name].pose == RrfCharacter.NO_POSE:
			continue
		_rest_speaker(speaker_name)

func drop_current() -> void:
	queue.drop_current()
	queue.start_next()

func show_speaker(speaker_name: String) -> void:
	_rest_speaker(speaker_name)

func hide_speaker(speaker_name: String) -> void:
	_hide(speaker_name)

func hide_rabbit() -> void:
	_hide(_place.rabbit_name)

func clear() -> void:
	queue.clear()

func _rest_speaker(speaker_name: String) -> void:
	if characters.has(speaker_name):
		characters[speaker_name].rest(_place.speakers[speaker_name].get(RrfOutsidePlace.FIELD_REST_POSE, 0))
		var rest_parts: Dictionary = _place.speakers[speaker_name].get(RrfOutsidePlace.FIELD_REST_PARTS, {})
		for part_index in rest_parts:
			characters[speaker_name].show_part_frame(part_index, rest_parts[part_index])
	else:
		actors[speaker_name].show_frame(0, 0)

func _hide(speaker_name: String) -> void:
	if characters.has(speaker_name):
		characters[speaker_name].hide()
	elif actors.has(speaker_name):
		actors[speaker_name].hide_actor()

func _variant(site: String, variants: Array) -> Array:
	if variants.size() == 1:
		return variants[0]
	return variants[_screen.pick(site, variants.size())]
