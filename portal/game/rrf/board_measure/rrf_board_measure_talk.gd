class_name RrfBoardMeasureTalk
extends RefCounted

const REST_POSE = 0

var babs: RrfCharacter = null
var rabbit: RrfCharacter = null
var queue: RrfClipQueue = null
var requested: Array[String] = []
var add_step = Callable()
var _screen: RrfScreen = null

static func create(screen: RrfScreen, sounds: TlcSoundPool) -> RrfBoardMeasureTalk:
	var talk = RrfBoardMeasureTalk.new()
	talk._screen = screen
	talk.babs = _character(screen, RrfAssets.BOARD_MEASURE_BABS_SHEET, RrfAssets.BOARD_MEASURE_BABS_LAYER)
	talk.rabbit = _character(screen, RrfAssets.BOARD_MEASURE_RABBIT_SHEET, RrfAssets.BOARD_MEASURE_RABBIT_LAYER)
	talk.queue = RrfClipQueue.create(screen, sounds)
	talk.rest()
	return talk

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
