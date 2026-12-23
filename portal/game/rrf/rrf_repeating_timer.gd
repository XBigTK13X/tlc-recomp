class_name RrfRepeatingTimer
extends RefCounted

var period_milliseconds = 0
var _accumulated_milliseconds = 0

static func create(milliseconds: int) -> RrfRepeatingTimer:
	var timer = RrfRepeatingTimer.new()
	timer.period_milliseconds = maxi(1, milliseconds)
	return timer

func advance(milliseconds: int) -> int:
	_accumulated_milliseconds += milliseconds
	var firings = _accumulated_milliseconds / period_milliseconds
	_accumulated_milliseconds -= firings * period_milliseconds
	return firings

func restart() -> void:
	_accumulated_milliseconds = 0
