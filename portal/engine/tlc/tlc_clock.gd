class_name TlcClock
extends Node

signal actors_stepping(tick_index: int)
signal ticked(tick_index: int)
signal advanced(milliseconds: int)
signal paused

const TICK_SECONDS = 0.1
const TICK_MICROSECONDS = 100000
const MAX_CATCH_UP_TICKS = 3
const MAX_ADVANCE_MICROSECONDS = MAX_CATCH_UP_TICKS * TICK_MICROSECONDS

var tick_count = 0
var _accumulated_microseconds = 0
var _unreported_microseconds = 0
var _paused = false
var _stopped = false

func _process(delta: float) -> void:
	advance(delta)

func advance(delta_seconds: float) -> void:
	if _paused or _stopped:
		return
	var delta_microseconds = int(round(delta_seconds * 1000000.0))
	_report_milliseconds(delta_microseconds)
	if _paused or _stopped:
		return
	_accumulated_microseconds += delta_microseconds
	var due_ticks = _accumulated_microseconds / TICK_MICROSECONDS
	if due_ticks <= 0:
		return
	_accumulated_microseconds -= due_ticks * TICK_MICROSECONDS
	if due_ticks > MAX_CATCH_UP_TICKS:
		due_ticks = MAX_CATCH_UP_TICKS
		_accumulated_microseconds = 0
	step_ticks(due_ticks)

func _report_milliseconds(delta_microseconds: int) -> void:
	_unreported_microseconds += mini(delta_microseconds, MAX_ADVANCE_MICROSECONDS)
	var milliseconds = _unreported_microseconds / 1000
	if milliseconds <= 0:
		return
	_unreported_microseconds -= milliseconds * 1000
	advanced.emit(milliseconds)

func step_ticks(count: int) -> void:
	for tick_number in count:
		if _stopped:
			return
		tick_count += 1
		actors_stepping.emit(tick_count)
		ticked.emit(tick_count)

func pause() -> void:
	_paused = true
	paused.emit()

func resume() -> void:
	_paused = false
	_accumulated_microseconds = 0
	_unreported_microseconds = 0

func is_paused() -> bool:
	return _paused

func stop() -> void:
	_stopped = true
	_accumulated_microseconds = 0

func is_stopped() -> bool:
	return _stopped
