class_name RrsRunwayObject
extends RefCounted

enum Kind { FITTING, WRONG, BARRIER, FALL }

const LAST_EVENT_IN_FRONT = 19

var kind: Kind
var picture: int
var lane: int
var event: int = 1
var burst_event: int = 0

func _init(object_kind: Kind, object_picture: int, object_lane: int) -> void:
	kind = object_kind
	picture = object_picture
	lane = object_lane

func is_in_front() -> bool:
	return kind != Kind.FALL and event <= LAST_EVENT_IN_FRONT
