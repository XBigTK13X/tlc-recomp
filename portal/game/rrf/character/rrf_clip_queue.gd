class_name RrfClipQueue
extends RefCounted

const MAX_ITEMS_PER_TICK = 100

var _screen: TlcScreen = null
var _sounds: TlcSoundPool = null
var _items: Array[RrfQueueItem] = []
var _running = false

static func create(screen: TlcScreen, sounds: TlcSoundPool) -> RrfClipQueue:
	var queue = RrfClipQueue.new()
	queue._screen = screen
	queue._sounds = sounds
	return queue

func add_clip(clip: RrfClip, character: RrfCharacter = null) -> void:
	var item = _clip_item(clip)
	item.character = character
	_items.append(item)

func add_sheet_clip(clip: RrfClip, sheet: TlcAnimationSheet, layer: int, position: Vector2i = Vector2i.ZERO) -> void:
	var item = _clip_item(clip)
	item.sheet = sheet
	item.layer = layer
	item.position = position
	_items.append(item)

func add_animation(sheet: TlcAnimationSheet, layer: int, position: Vector2i = Vector2i.ZERO, first_frame: int = 0, end_frame: int = TlcActor.NO_END_FRAME) -> void:
	_items.append(_animation_item(sheet, layer, position, first_frame, end_frame))

func add_actor_animation(actor: TlcActor, sheet: TlcAnimationSheet, keeps_last_frame: bool, position: Vector2i = Vector2i.ZERO, first_frame: int = 0, end_frame: int = TlcActor.NO_END_FRAME) -> void:
	var item = _animation_item(sheet, 0, position, first_frame, end_frame)
	item.actor = actor
	item.keeps_last_frame = keeps_last_frame
	_items.append(item)

func add_sound(sound_key: String, loops: bool = false) -> void:
	var item = RrfQueueSound.new()
	item.sound_key = sound_key
	item.loops = loops
	item.sounds = _sounds
	_items.append(item)

func add_action(action: RrfQueueAction) -> void:
	_items.append(action)

func is_busy() -> bool:
	return not _items.is_empty()

func clear() -> void:
	while not _items.is_empty():
		_items.pop_front().finish()

func drop_current() -> void:
	if is_busy():
		_items.pop_front().finish()

func drop_started_clip() -> void:
	if is_busy() and _items[0] is RrfQueueClip and _items[0].started:
		drop_current()

func drop_sounds(keys: Array) -> void:
	for ii in range(_items.size() - 1, -1, -1):
		var item = _items[ii] as RrfQueueClip
		if item != null and keys.has(item.clip.sound_key):
			_items.remove_at(ii)
			item.finish()

func start_next() -> void:
	if is_busy() and not _items[0].started:
		tick()

func tick() -> void:
	if _running:
		return
	_running = true
	for ii in MAX_ITEMS_PER_TICK:
		if _items.is_empty():
			break
		var item = _items[0]
		var goes_on = item.run()
		if _items.is_empty() or _items[0] != item:
			continue
		if goes_on:
			break
		_items.pop_front()
		item.finish()
	_running = false

func _clip_item(clip: RrfClip) -> RrfQueueClip:
	var item = RrfQueueClip.new()
	item.clip = clip
	item.screen = _screen
	item.sounds = _sounds
	return item

func _animation_item(sheet: TlcAnimationSheet, layer: int, position: Vector2i, first_frame: int, end_frame: int) -> RrfQueueAnimation:
	var item = RrfQueueAnimation.new()
	item.sheet = sheet
	item.layer = layer
	item.position = position
	item.first_frame = first_frame
	item.end_frame = end_frame
	item.screen = _screen
	item.sounds = _sounds
	return item
