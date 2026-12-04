class_name TlcClock
extends Node

signal actors_stepping(tick_index: int)
signal ticked(tick_index: int)

const TICK_SECONDS = 0.1
const TICK_MICROSECONDS = 100000
const MAX_CATCH_UP_TICKS = 3

var tick_count = 0
var _accumulated_microseconds = 0
var _paused = false
var _stopped = false

func _process(delta: float) -> void:
	advance(delta)

func advance(delta_seconds: float) -> void:
	if _paused or _stopped:
		return
	_accumulated_microseconds += int(round(delta_seconds * 1000000.0))
	var due_ticks = _accumulated_microseconds / TICK_MICROSECONDS
	if due_ticks <= 0:
		return
	_accumulated_microseconds -= due_ticks * TICK_MICROSECONDS
	if due_ticks > MAX_CATCH_UP_TICKS:
		due_ticks = MAX_CATCH_UP_TICKS
		_accumulated_microseconds = 0
	step_ticks(due_ticks)

func step_ticks(count: int) -> void:
	for tick_number in count:
		if _stopped:
			return
		tick_count += 1
		actors_stepping.emit(tick_count)
		ticked.emit(tick_count)

func pause() -> void:
	_paused = true

func resume() -> void:
	_paused = false
	_accumulated_microseconds = 0

func is_paused() -> bool:
	return _paused

func stop() -> void:
	_stopped = true
	_accumulated_microseconds = 0

func is_stopped() -> bool:
	return _stopped
