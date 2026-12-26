class_name RrsLips
extends RefCounted

signal finished

const ROW_MILLISECONDS = 125

var counts_only = false
var _mouths: Array = []
var _actor: TlcActor = null
var _index_offset = 0
var _rest_event = 0
var _next_row = 0
var _elapsed_milliseconds = 0

func start(mouths: Array, actor: TlcActor, index_offset: int, rest_event: int) -> bool:
	stop()
	if mouths.is_empty():
		return false
	_mouths = mouths
	_actor = actor
	_index_offset = index_offset
	_rest_event = rest_event
	return true

func advance(milliseconds: int) -> void:
	if not is_running():
		return
	_elapsed_milliseconds += milliseconds
	if _elapsed_milliseconds < ROW_MILLISECONDS * (_next_row + 1):
		return
	if _next_row < _mouths.size():
		var row = _next_row
		_next_row += 1
		_show(int(_mouths[row]) + _index_offset)
		return
	var actor = _actor
	var rest_event = _rest_event
	stop()
	if not counts_only:
		actor.show_event(rest_event)
	finished.emit()

func stop() -> void:
	_mouths = []
	_actor = null
	_next_row = 0
	_elapsed_milliseconds = 0

func is_running() -> bool:
	return _actor != null

func _show(event_index: int) -> void:
	if not counts_only:
		_actor.show_event(event_index)
