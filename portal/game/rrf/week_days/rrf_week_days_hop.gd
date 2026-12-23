class_name RrfWeekDaysHop
extends RefCounted

const FIELD_TRACK = "track"
const FIELD_DAYS = "days"
const FIELD_FRAME = "frame"
const FIELD_CLIP = "clip"
const QUEUE_COUNT = 2

var frame = 0
var day_queues: Array[RrfClipQueue] = []
var _screen: RrfOutsideScreen = null
var _rabbit: RrfCharacter = null
var _speaker: RrfCharacter = null
var _track: RrfTrack = null
var _days: Array = []

static func create(screen: RrfOutsideScreen, hop: Dictionary, rabbit: RrfCharacter, speaker: RrfCharacter) -> RrfWeekDaysHop:
	var reward = RrfWeekDaysHop.new()
	reward._screen = screen
	reward._rabbit = rabbit
	reward._speaker = speaker
	reward._track = screen.module.clips().clip(str(hop[FIELD_TRACK])).track
	reward._days = hop[FIELD_DAYS]
	for ii in QUEUE_COUNT:
		reward.day_queues.append(RrfClipQueue.create(screen, screen.sounds))
	return reward

func action() -> RrfQueueAction:
	return RrfQueueAction.create(Callable(), _step, _is_hopping, clear)

func clear() -> void:
	for queue in day_queues:
		queue.clear()

func _is_hopping() -> bool:
	return frame < _track.frame_count

func _step() -> void:
	for queue in day_queues:
		queue.tick()
	_rabbit.show_track_frame(_track, frame)
	for day in _days.size():
		if int(_days[day][FIELD_FRAME]) == frame:
			var queue = day_queues[day % QUEUE_COUNT]
			queue.add_clip(_screen.module.clips().clip(str(_days[day][FIELD_CLIP])), _speaker)
			queue.start_next()
	frame += 1
