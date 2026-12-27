class_name RrsRoomRules
extends RefCounted

enum Opening { INTRODUCTION, SILENT, UNFINISHED, REWARD }

const KIND_SCIENCE = "science"
const KIND_JOURNAL = "journal"
const KIND_EMAIL = "email"
const HOLDER_OPEN_EVENTS = {KIND_SCIENCE: 11, KIND_JOURNAL: 5, KIND_EMAIL: 5}
const HOLDER_SOUNDS = {
	KIND_SCIENCE: RrsAssets.ACTIVITY_ROOM_HOLDER_SCIENCE_SOUND,
	KIND_JOURNAL: RrsAssets.ACTIVITY_ROOM_HOLDER_JOURNAL_SOUND,
	KIND_EMAIL: RrsAssets.ACTIVITY_ROOM_HOLDER_EMAIL_SOUND,
}
const WAYS_IN = {
	KIND_JOURNAL: {"region": RrsAssets.ACTIVITY_ROOM_JOURNAL_REGION, "sound": RrsAssets.ACTIVITY_ROOM_ENTER_JOURNAL_SOUND},
	KIND_EMAIL: {"region": RrsAssets.ACTIVITY_ROOM_EMAIL_REGION, "sound": RrsAssets.ACTIVITY_ROOM_ENTER_EMAIL_SOUND},
}
const FLIGHT_STEPS = 20
const FLIGHT_FRONT_STEP = 19

static func opening(kind: String, finished: bool, has_work: bool, rewarded: int, stage: int) -> Opening:
	if finished:
		return Opening.SILENT if rewarded > stage else Opening.REWARD
	if not has_work:
		return Opening.INTRODUCTION
	return Opening.SILENT if kind == KIND_SCIENCE else Opening.UNFINISHED

static func visitor_waits(finished: bool, has_work: bool) -> bool:
	return has_work and not finished

static func visitor_opens_activity(kind: String, finished: bool) -> bool:
	return kind == KIND_SCIENCE and not finished

static func flight_offset(way: Vector2i, step: int) -> Vector2i:
	return way * step / FLIGHT_STEPS
