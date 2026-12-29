class_name RrsActivityRoomScreen
extends RrsRoomScreen

const SAM_TOP = 300
const VISITOR_PLACE_KIND = "sequence_region"

var activity = 0
var kind = ""
var finished = false
var opening = RrsRoomRules.Opening.SILENT
var sam: RrsSam = null
var visitor: RrsWorldVisitor = null
var talker: RrsActivityRoomTalker = null
var reward: RrsRoomReward = null
var _visitor_place_row = -1
var _entering_sound = ""
var _visitor_was_dismissed = false

func enter() -> void:
	var record = session().record()
	activity = clampi(int(record.activity), 0, RrsProgress.LAST_ACTIVITY)
	finished = int(record.finished) == RrsProgress.FINISHED
	var room: Dictionary = words().table(RrsAssets.TABLE_ACTIVITY_ROOMS)[RrsAssets.ACTIVITY_ROOM_FIELD_ACTIVITIES][activity]
	kind = str(room.kind)
	var has_work = session().unfinished.has(kind)
	opening = RrsRoomRules.opening(kind, finished, has_work, int(record.rewarded), int(record.stage))
	open_room(str(room.finished.composition if finished else room.composition), str(room.music))
	_visitor_place_row = room_composition.rows.find_custom(func(row): return row.kind == VISITOR_PLACE_KIND)
	visitor = RrsWorldVisitor.create(self, room_composition)
	if RrsRoomRules.visitor_waits(finished, has_work):
		visitor.stand_waiting()
	sam = RrsSam.create(self)
	sam.stand_at(Vector2i(int(room.sam_left), SAM_TOP), bool(room.sam_faces_left))
	talker = RrsActivityRoomTalker.create(self, sam, visitor, activity)
	reward = RrsRoomReward.create(self, talker, kind, activity)
	if finished and opening == RrsRoomRules.Opening.SILENT:
		reward.stand_open()

func exit() -> void:
	talker.stop()
	super()

func zone_at(point: Vector2i) -> String:
	if _is_on_visitor(point):
		return "visitor" if finished or RrsRoomRules.visitor_opens_activity(kind, finished) else super(point)
	if reward.holder.is_opaque_at(point):
		return super(point) if finished else "holder"
	if sam.bounds().has_point(point):
		return "sam"
	if region_has(RrsAssets.ROOM_CLOSED_DOOR, point) or region_has(RrsAssets.ROOM_OPEN_DOOR, point):
		return "door"
	if RrsRoomRules.WAYS_IN.has(kind) and region_has(RrsRoomRules.WAYS_IN[kind].region, point):
		return "way_in"
	return super(point)

func click(point: Vector2i) -> void:
	if is_locked:
		return
	_interrupt()
	if _is_on_visitor(point):
		if RrsRoomRules.visitor_opens_activity(kind, finished):
			_open_activity()
		elif finished:
			talker.say_plain_line()
	elif reward.holder.is_opaque_at(point):
		if not finished:
			talker.say_holder_line()
	elif sam.bounds().has_point(point):
		talker.say_sam_line(finished)
	elif region_has(RrsAssets.ROOM_CLOSED_DOOR, point):
		talker.say_door_line()
	elif region_has(RrsAssets.ROOM_OPEN_DOOR, point):
		_leave()
	elif RrsRoomRules.WAYS_IN.has(kind) and region_has(RrsRoomRules.WAYS_IN[kind].region, point):
		is_locked = true
		_entering_sound = RrsRoomRules.WAYS_IN[kind].sound
		play_sound(_entering_sound)

func _update(milliseconds: int) -> void:
	talker.update(milliseconds)
	reward.update()
	if _entering_sound != "" and not module.host.sound_pool.is_active(module.sound_handles.get(_entering_sound, TlcSoundPool.NO_HANDLE)):
		_open_activity()
	elif has_stepped and not is_locked and is_top_screen():
		talker.count_idle(milliseconds)

func _step() -> void:
	if not has_stepped:
		_start_opening()
	talker.step()
	reward.step()
	if not talker.line_queue.is_running():
		start_music()

func _start_opening() -> void:
	match opening:
		RrsRoomRules.Opening.INTRODUCTION:
			talker.say_introduction()
		RrsRoomRules.Opening.UNFINISHED:
			talker.say_unfinished_line()
		RrsRoomRules.Opening.REWARD:
			session().mark_rewarded()
			reward.start()

func _press_enter() -> void:
	if finished:
		_leave()
	else:
		_open_activity()

func _drop_line() -> void:
	if opening != RrsRoomRules.Opening.REWARD:
		opening = RrsRoomRules.Opening.SILENT
	talker.interrupt()
	reward.line_is_over()

func _interrupt() -> void:
	_drop_line()
	if finished and not _visitor_was_dismissed:
		_visitor_was_dismissed = true
		talker.dismiss_visitor()

func _is_on_visitor(point: Vector2i) -> bool:
	return covers(room_composition.row_rect(_visitor_place_row), point) or [visitor.arrival, visitor.departure, visitor.waiting].any(func(actor): return actor.is_opaque_at(point))

func _open_activity() -> void:
	is_locked = true
	has_left = true
	module.travel(kind)

func _leave() -> void:
	leave_by_door()
	module.travel(RrsModule.PROGRESS_SCREEN)
