class_name RrfCoinCounterTalk
extends RefCounted

const REST_POSE = 0
const FIELD_REFUSED = "refused"

var machine: RrfCharacter = null
var queue: RrfClipQueue = null
var requested: Array[String] = []
var _screen: RrfScreen = null
var _table: Dictionary = {}

static func create(screen: RrfScreen, table: Dictionary, sounds: TlcSoundPool) -> RrfCoinCounterTalk:
	var talk = RrfCoinCounterTalk.new()
	talk._screen = screen
	talk._table = table
	talk.machine = RrfCharacter.create(screen, RrfCharacterSheet.from_pack(screen.stage.pack, RrfAssets.COIN_COUNTER_MACHINE_SHEET), RrfAssets.COIN_COUNTER_MACHINE_LAYER)
	talk.queue = RrfClipQueue.create(screen, sounds)
	talk.rest_pose()
	return talk

func say(clips: Array[int]) -> void:
	for clip_id in clips:
		_add(str(clip_id), machine)

func say_as(clip_id: int, character: RrfCharacter) -> void:
	_add(str(clip_id), character)

func add_sounds(keys: Array) -> void:
	for key in keys:
		requested.append(str(key))
		queue.add_sound(str(key))

func say_refusal() -> void:
	_add(str(int(_table[FIELD_REFUSED])), null)

func add_coin(kind: int) -> void:
	var sheet = _screen.stage.pack.sheet(RrfAssets.COIN_COUNTER_SLOT_SHEET)
	queue.add_animation(sheet, RrfAssets.COIN_COUNTER_SLOT_LAYER, Vector2i.ZERO, kind, kind + 1)

func add_step(step: Callable) -> void:
	queue.add_action(RrfQueueAction.create(step))

func add_action(action: RrfQueueAction) -> void:
	queue.add_action(action)

func start() -> void:
	queue.start_next()

func is_speaking() -> bool:
	return queue.is_busy()

func tick() -> void:
	queue.tick()
	if not queue.is_busy():
		machine.tick(_screen.module.random_pick)

func rest_pose() -> void:
	machine.rest(REST_POSE)

func clear() -> void:
	queue.clear()
	requested.clear()

func _add(key: String, character: RrfCharacter) -> void:
	requested.append(key)
	queue.add_clip(_screen.module.clips().clip(key), character)
