class_name RrfBoardMeasureTalk
extends RefCounted

const REST_POSE = 0
const TAKEN_TIP = 0
const STACKED_TIP = 1
const COVERED_TIP = 2

var babs: RrfCharacter = null
var rabbit: RrfCharacter = null
var queue: RrfClipQueue = null
var requested: Array[String] = []
var add_step = Callable()
var is_first_greeting = false
var _pending_tips: Array = []
var _explains_next = true
var _screen: RrfScreen = null

static func create(screen: RrfScreen, sounds: TlcSoundPool) -> RrfBoardMeasureTalk:
	var talk = RrfBoardMeasureTalk.new()
	talk._screen = screen
	talk.babs = _character(screen, RrfAssets.BOARD_MEASURE_BABS_SHEET, RrfAssets.BOARD_MEASURE_BABS_LAYER)
	talk.rabbit = _character(screen, RrfAssets.BOARD_MEASURE_RABBIT_SHEET, RrfAssets.BOARD_MEASURE_RABBIT_LAYER)
	talk.queue = RrfClipQueue.create(screen, sounds)
	talk.rest()
	return talk

func greet(speeches: RrfBoardMeasureSpeeches, is_first_visit: bool) -> void:
	is_first_greeting = is_first_visit
	if is_first_visit:
		_pending_tips = [TAKEN_TIP, STACKED_TIP, COVERED_TIP]
	say(speeches.greeting(is_first_visit))

func end_greeting() -> void:
	is_first_greeting = false
	clear()
	rest()

func due_tips(speeches: RrfBoardMeasureSpeeches, numbers: Array) -> Array[Dictionary]:
	var speech: Array[Dictionary] = []
	for number in numbers:
		if _pending_tips.has(number):
			_pending_tips.erase(number)
			speech.append_array(speeches.tip(number))
	return speech

func takes_explanation() -> bool:
	var explains = _explains_next
	_explains_next = not _explains_next
	return explains

func say_sounds(keys: Array) -> void:
	for key in keys:
		requested.append(str(key))
		queue.add_clip(_screen.module.clips().clip(str(key)))

func say(speech: Array[Dictionary]) -> void:
	for line in speech:
		if line.has("step"):
			add_step.call(queue, line.step)
			continue
		var key = str(line.get("gesture", line.get("clip")))
		requested.append(key)
		queue.add_clip(_screen.module.clips().clip(key), babs if line.speaker == RrfBoardMeasureSpeeches.BABS else rabbit)
	queue.start_next()

func rest() -> void:
	babs.rest(REST_POSE)
	rabbit.rest(REST_POSE)

func is_speaking() -> bool:
	return queue.is_busy()

func tick() -> void:
	queue.tick()
	if not queue.is_busy():
		babs.tick(_screen.module.random_pick)

func clear() -> void:
	queue.clear()
	requested.clear()

static func _character(screen: RrfScreen, key: String, layer: int) -> RrfCharacter:
	return RrfCharacter.create(screen, RrfCharacterSheet.from_pack(screen.stage.pack, key), layer)
