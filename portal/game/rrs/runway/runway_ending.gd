class_name RrsRunwayEnding
extends RefCounted

enum Kind { FINISHED, FALL, OUT_OF_LIVES }
enum Cue { LINE, TUNE }

const LAST_EVENTS = {Kind.FINISHED: 29, Kind.FALL: 8, Kind.OUT_OF_LIVES: 13}
const LINE_AFTER_EVENT = 14
const TUNE_AFTER_EVENT = 16

var kind: Kind
var event: int = 1
var is_picture_done: bool = false
var _has_stood: bool = false

func _init(ending_kind: Kind) -> void:
	kind = ending_kind

func step() -> Array[Cue]:
	var cues: Array[Cue] = []
	if is_picture_done:
		_has_stood = true
		return cues
	if kind == Kind.FINISHED and event == LINE_AFTER_EVENT:
		cues.append(Cue.LINE)
	if kind == Kind.FINISHED and event == TUNE_AFTER_EVENT:
		cues.append(Cue.TUNE)
	var last: int = LAST_EVENTS[kind]
	event += 1
	if event == last - 1:
		event = last
	is_picture_done = event == last
	return cues

func is_over(tune_active: bool, skipped: bool) -> bool:
	if not _has_stood:
		return false
	return kind != Kind.FINISHED or skipped or not tune_active
