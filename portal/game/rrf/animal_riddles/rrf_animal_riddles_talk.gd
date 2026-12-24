class_name RrfAnimalRiddlesTalk
extends RefCounted

const REST_POSE = 0
const BUTTON_SHOW_INTERVAL = 5

var babs: RrfCharacter = null
var queue: RrfClipQueue = null
var requested: Array[String] = []
var show_button = Callable()
var _screen: RrfScreen = null
var _was_speaking = false

static func create(screen: RrfScreen, sounds: TlcSoundPool) -> RrfAnimalRiddlesTalk:
	var talk = RrfAnimalRiddlesTalk.new()
	talk._screen = screen
	var sheet = RrfCharacterSheet.from_pack(screen.stage.pack, RrfAssets.ANIMAL_RIDDLES_BABS_SHEET)
	talk.babs = RrfCharacter.create(screen, sheet, RrfAssets.ANIMAL_RIDDLES_BABS_LAYER)
	talk.babs.rest(REST_POSE)
	talk.queue = RrfClipQueue.create(screen, sounds)
	return talk

func say(speech: Array[Dictionary]) -> void:
	for line in speech:
		if line.has("button_show"):
			queue.add_action(_button_show())
		elif line.has("gesture"):
			_add(str(line.gesture), babs)
		else:
			_add(str(line.clip), babs if line.speaker == RrfAnimalRiddlesRules.SPEAKER_BABS else null)
	queue.start_next()
	_was_speaking = true

func say_sounds(keys: Array) -> void:
	for key in keys:
		_add(str(key), null)
	queue.start_next()
	_was_speaking = true

func rest() -> void:
	_was_speaking = false
	babs.rest(REST_POSE)

func is_speaking() -> bool:
	return queue.is_busy()

func tick() -> void:
	queue.tick()
	if queue.is_busy():
		return
	if _was_speaking:
		rest()
	babs.tick(_screen.module.random_pick)

func clear() -> void:
	queue.clear()
	requested.clear()

func _button_show() -> RrfQueueAction:
	var step = func(tick_number: int):
		if tick_number % BUTTON_SHOW_INTERVAL == 0:
			show_button.call(tick_number / BUTTON_SHOW_INTERVAL)
	return RrfQueueAction.counted(BUTTON_SHOW_INTERVAL * RrfAnimalRiddlesMachine.COLUMN_COUNT, func(): pass, step)

func _add(key: String, character: RrfCharacter) -> void:
	requested.append(key)
	queue.add_clip(_screen.module.clips().clip(key), character)
