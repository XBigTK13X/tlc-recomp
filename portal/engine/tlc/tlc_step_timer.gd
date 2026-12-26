class_name TlcStepTimer
extends RefCounted

var period_milliseconds = 0
var allowed_delay_milliseconds = -1
var _elapsed_milliseconds = 0
var _due_milliseconds = 0

static func create(period: int, allowed_delay: int = -1) -> TlcStepTimer:
	var timer = TlcStepTimer.new()
	timer.period_milliseconds = maxi(1, period)
	timer.allowed_delay_milliseconds = allowed_delay
	timer.restart()
	return timer

func advance(milliseconds: int) -> bool:
	_elapsed_milliseconds += milliseconds
	if _elapsed_milliseconds <= _due_milliseconds:
		return false
	_due_milliseconds += period_milliseconds
	var allowed_delay = allowed_delay_milliseconds if allowed_delay_milliseconds >= 0 else period_milliseconds / 2
	if _elapsed_milliseconds > _due_milliseconds + allowed_delay:
		_due_milliseconds = _elapsed_milliseconds + period_milliseconds
	return true

func restart() -> void:
	_elapsed_milliseconds = 0
	_due_milliseconds = period_milliseconds
