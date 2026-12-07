class_name Rr2MainMenuTour
extends RefCounted

var steps: Array = []
var next_index = 0
var _pause_ticks = -1

static func create(tour_steps: Array) -> Rr2MainMenuTour:
	var tour = Rr2MainMenuTour.new()
	tour.steps = tour_steps
	return tour

func is_over() -> bool:
	return next_index >= steps.size()

func next_step() -> Dictionary:
	if _pause_ticks < 0:
		_pause_ticks = ceili(float(steps[next_index].pause) / TlcSequence.MILLISECONDS_PER_TICK)
	if _pause_ticks > 0:
		_pause_ticks -= 1
		return {}
	_pause_ticks = -1
	next_index += 1
	return steps[next_index - 1]
