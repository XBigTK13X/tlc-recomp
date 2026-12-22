class_name RrkDinerLineupQueue
extends RefCounted

var _segments: Array = []
var _done: Callable = Callable()

static func segment(talker: RrkDinerLineupTalker, steps: Array) -> Dictionary:
	return {"talker": talker, "steps": steps}

func is_pending() -> bool:
	return _done.is_valid()

func start(segments: Array, done: Callable) -> void:
	_segments = segments.duplicate()
	_done = done
	_next()

func skip() -> void:
	var talkers = _segments.map(func(entry): return entry.talker)
	_segments.clear()
	for talker in talkers:
		talker.stop()
	_next()

func clear() -> void:
	_segments.clear()
	_done = Callable()

func _next() -> void:
	if not _segments.is_empty():
		var entry: Dictionary = _segments.pop_front()
		entry.talker.perform(entry.steps, _next)
		return
	var done = _done
	_done = Callable()
	if done.is_valid():
		done.call()
