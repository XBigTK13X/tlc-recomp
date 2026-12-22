class_name RrkCampLibraryNarrator
extends RefCounted

var screen: RrkCampScreen = null
var active = false
var handle = TlcSoundPool.NO_HANDLE
var highlighted = 0
var _items: Array = []
var _current: Dictionary = {}
var _elapsed = 0
var _generation = 0
var _highlight: Callable = Callable()
var _done: Callable = Callable()

func _init(owner_screen: RrkCampScreen) -> void:
	screen = owner_screen

func play(items: Array, highlight: Callable = Callable(), done: Callable = Callable()) -> void:
	cancel()
	active = true
	_generation += 1
	_items = items.duplicate()
	_highlight = highlight
	_done = done
	_next()

func cancel() -> void:
	_generation += 1
	var stopped = handle
	handle = TlcSoundPool.NO_HANDLE
	var was_active = active
	active = false
	_items.clear()
	_current = {}
	_done = Callable()
	if stopped != TlcSoundPool.NO_HANDLE:
		screen.pool.stop(stopped)
	if was_active:
		_set_highlight(0)

func advance(milliseconds: int) -> void:
	if not active or _current.is_empty():
		return
	_elapsed += milliseconds
	_set_highlight(_count_at(_current.get("cues", []), _elapsed))

func on_sound_finished(finished_handle: int) -> void:
	if active and finished_handle == handle:
		_finish_item()

static func _count_at(cues: Array, elapsed: int) -> int:
	var total = 0
	for ii in cues.size():
		total += int(cues[ii])
		if elapsed < total:
			return ii + 1
	return 0

func _next() -> void:
	if _items.is_empty():
		active = false
		_current = {}
		var done = _done
		_done = Callable()
		if done.is_valid():
			done.call()
		return
	_current = _items.pop_front()
	_elapsed = 0
	var before: Callable = _current.get("before", Callable())
	if before.is_valid():
		before.call()
	_set_highlight(_count_at(_current.get("cues", []), 0))
	handle = screen.play_clip(_current.sound)
	if not screen.pool.is_active(handle):
		_finish_item()

func _finish_item() -> void:
	handle = TlcSoundPool.NO_HANDLE
	_set_highlight(0)
	var finished = _current
	_current = {}
	var after: Callable = finished.get("after", Callable())
	var generation = _generation
	if after.is_valid():
		after.call()
	if active and generation == _generation:
		_next()

func _set_highlight(count: int) -> void:
	if count == highlighted:
		return
	highlighted = count
	if _highlight.is_valid():
		_highlight.call(count)
