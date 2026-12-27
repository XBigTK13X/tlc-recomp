class_name RrsRoomTalker
extends RefCounted

const IDLE_MILLISECONDS = 60000

var sam: RrsSam = null
var visitor: RrsWorldVisitor = null
var line_queue: RrsLineQueue = null
var idle_milliseconds = 0
var _screen: RrsScreen = null
var _plain_lines: Array = []
var _cue_movement = false

func prepare(screen: RrsScreen, standing_sam: RrsSam, room_visitor: RrsWorldVisitor) -> void:
	_screen = screen
	sam = standing_sam
	visitor = room_visitor
	_plain_lines = screen.words().table(RrsAssets.TABLE_ROOM_SPEECH)[RrsAssets.ROOM_SPEECH_FIELD_ALREADY_FINISHED].sounds
	line_queue = RrsLineQueue.create(screen, _take_cue, _is_cue_busy, _talker)
	line_queue.ended.connect(restart_idle)

func say_reminder() -> void:
	pass

func say_any(lists: Array) -> void:
	line_queue.start(lists[_screen.session().random.randi_range(0, lists.size() - 1)])

func say_plain_line_of(turns_name: String) -> void:
	var session = _screen.session()
	var count = _plain_lines.size()
	var previous: int = session.line_turns.get(turns_name, -1)
	var chosen = next_different(previous, session.random.randi_range(0, count - 1), count)
	session.line_turns[turns_name] = chosen
	line_queue.start([{"sound": _plain_lines[chosen]}])

static func next_different(previous: int, drawn: int, count: int) -> int:
	return (drawn + 1) % count if drawn == previous else drawn

func interrupt() -> void:
	line_queue.stop()
	_cue_movement = false
	visitor.returns_after_leaving = false
	restart_idle()

func dismiss_visitor() -> void:
	visitor.leave()

func update(milliseconds: int) -> void:
	visitor.update()
	line_queue.advance(milliseconds)

func step() -> void:
	sam.talking = line_queue.is_talking(sam.head)
	sam.step()
	visitor.talking = line_queue.is_talking(visitor.waiting)
	visitor.step()

func count_idle(milliseconds: int) -> void:
	if line_queue.is_running():
		return
	idle_milliseconds += milliseconds
	if idle_milliseconds >= IDLE_MILLISECONDS:
		restart_idle()
		say_reminder()

func restart_idle() -> void:
	idle_milliseconds = 0

func stop() -> void:
	line_queue.stop()

func _take_cue(cue: String) -> void:
	if cue == RrsLineQueue.CUE_VISITOR:
		visitor.arrive()
	elif cue == RrsLineQueue.CUE_VISITOR_LEAVES:
		visitor.leave()
	else:
		return
	_cue_movement = true

func _is_cue_busy() -> bool:
	_cue_movement = _cue_movement and visitor.is_moving()
	return _cue_movement

func _talker(speaker: String) -> Dictionary:
	if speaker == RrsLineQueue.CUE_SAM:
		return {"actor": sam.head, "offset": RrsSam.MOUTH_OFFSET, "rest": RrsSam.HEAD_REST_EVENT, "is_hidden": false}
	return {"actor": visitor.waiting, "offset": RrsWorldVisitor.MOUTH_OFFSET, "rest": RrsWorldVisitor.REST_EVENT, "is_hidden": visitor.state != RrsWorldVisitor.State.WAITING}
