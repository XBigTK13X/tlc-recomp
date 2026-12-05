class_name TlcAnimationEvent
extends RefCounted

var offset_x = 0
var offset_y = 0
var code = 0
var flags = 0

static func create(event_x: int, event_y: int, event_code: int, event_flags: int) -> TlcAnimationEvent:
	var event = TlcAnimationEvent.new()
	event.offset_x = event_x
	event.offset_y = event_y
	event.code = event_code
	event.flags = event_flags
	return event

static func from_dictionary(values: Dictionary) -> TlcAnimationEvent:
	return create(int(values.x), int(values.y), int(values.code), int(values.flags))

func is_cel() -> bool:
	return code >= 0

func signed_flags() -> int:
	if flags >= 0x8000:
		return flags - 0x10000
	return flags
