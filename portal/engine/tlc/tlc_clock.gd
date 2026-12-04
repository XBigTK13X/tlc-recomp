class_name TlcClock
extends Node

signal ticked(tick_index: int)

const TICK_SECONDS = 0.1
const MAX_CATCH_UP_TICKS = 3

var tick_count = 0
var _accumulated_seconds = 0.0
var _paused = false
var _stopped = false

func _process(delta: float) -> void:
	advance(delta)

func advance(delta_seconds: float) -> void:
	if _paused or _stopped:
		return
	_accumulated_seconds += delta_seconds
	var due_ticks = int(floor(_accumulated_seconds / TICK_SECONDS))
	if due_ticks <= 0:
		return
	_accumulated_seconds -= due_ticks * TICK_SECONDS
	if due_ticks > MAX_CATCH_UP_TICKS:
		due_ticks = MAX_CATCH_UP_TICKS
		_accumulated_seconds = 0.0
	step_ticks(due_ticks)

func step_ticks(count: int) -> void:
	for tick_number in count:
		if _stopped:
			return
		tick_count += 1
		ticked.emit(tick_count)

func pause() -> void:
	_paused = true

func resume() -> void:
	_paused = false
	_accumulated_seconds = 0.0

func is_paused() -> bool:
	return _paused

func stop() -> void:
	_stopped = true
	_accumulated_seconds = 0.0

func is_stopped() -> bool:
	return _stopped
