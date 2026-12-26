class_name RrsMirrorHallTalker
extends RefCounted

const IDLE_MILLISECONDS = 60000
const REMINDER_TURNS = "mirror_hall_reminder"
const PLAIN_LINE_TURNS = "mirror_hall_plain_line"

var sam: RrsSam = null
var visitor: RrsWorldVisitor = null
var line_queue: RrsLineQueue = null
var idle_milliseconds = 0
var music_started = false
var _screen: RrsScreen = null
var _table: Dictionary = {}
var _plain_lines: Array = []
var _music: TlcMusicPlayer = null
var _cue_movement = false

static func create(screen: RrsScreen, standing_sam: RrsSam, hall_visitor: RrsWorldVisitor) -> RrsMirrorHallTalker:
	var talker = RrsMirrorHallTalker.new()
	talker._screen = screen
	talker.sam = standing_sam
	talker.visitor = hall_visitor
	talker._table = screen.words().table(RrsAssets.TABLE_MIRROR_HALL)
	talker._plain_lines = screen.words().table(RrsAssets.TABLE_ROOM_SPEECH)[RrsAssets.ROOM_SPEECH_FIELD_ALREADY_FINISHED].sounds
	talker.line_queue = RrsLineQueue.create(screen, talker._take_cue, talker._is_cue_busy, talker._talker)
	talker.line_queue.ended.connect(talker.restart_idle)
	talker._music = screen.module.host.use_music_player()
	talker._music.stop()
	talker._music.seamless_loops = true
	return talker

func say_introduction(level: int) -> void:
	var lists: Array = _table[RrsAssets.MIRROR_HALL_FIELD_INTRODUCTIONS]
	line_queue.start(lists[clampi(level, 0, lists.size() - 1)])

func say_praise() -> void:
	_say_any(RrsAssets.MIRROR_HALL_FIELD_PRAISE)

func say_door_line() -> void:
	_say_any(RrsAssets.MIRROR_HALL_FIELD_DOOR_LINES)

func say_sam_line() -> void:
	_say_any(RrsAssets.MIRROR_HALL_FIELD_SAM_LINES)

func say_reminder() -> void:
	var lists: Array = _table[RrsAssets.MIRROR_HALL_FIELD_REMINDERS]
	line_queue.start(lists[_screen.session().next_turn(REMINDER_TURNS, lists.size())])

func say_plain_line() -> void:
	var session = _screen.session()
	var count = _plain_lines.size()
	var previous: int = session.line_turns.get(PLAIN_LINE_TURNS, -1)
	var chosen = RrsMirrorHallRules.next_different(previous, session.random.randi_range(0, count - 1), count)
	session.line_turns[PLAIN_LINE_TURNS] = chosen
	line_queue.start([{"sound": _plain_lines[chosen]}])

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

func start_music_if_quiet() -> void:
	if music_started or line_queue.is_running():
		return
	music_started = true
	_music.play(str(_table[RrsAssets.MIRROR_HALL_FIELD_MUSIC]), true)
	_screen.module.apply_music()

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
	_music.stop()

func _say_any(field: String) -> void:
	var lists: Array = _table[field]
	line_queue.start(lists[_screen.session().random.randi_range(0, lists.size() - 1)])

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
