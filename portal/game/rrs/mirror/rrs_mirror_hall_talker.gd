class_name RrsMirrorHallTalker
extends RrsRoomTalker

const REMINDER_TURNS = "mirror_hall_reminder"
const PLAIN_LINE_TURNS = "mirror_hall_plain_line"

var music_started = false
var _table: Dictionary = {}
var _music: TlcMusicPlayer = null

static func create(screen: RrsScreen, standing_sam: RrsSam, hall_visitor: RrsWorldVisitor) -> RrsMirrorHallTalker:
	var talker = RrsMirrorHallTalker.new()
	talker.prepare(screen, standing_sam, hall_visitor)
	talker._table = screen.words().table(RrsAssets.TABLE_MIRROR_HALL)
	talker._music = screen.module.host.use_music_player()
	talker._music.stop()
	talker._music.seamless_loops = true
	return talker

func say_introduction(level: int) -> void:
	var lists: Array = _table[RrsAssets.MIRROR_HALL_FIELD_INTRODUCTIONS]
	line_queue.start(lists[clampi(level, 0, lists.size() - 1)])

func say_praise() -> void:
	say_any(_table[RrsAssets.MIRROR_HALL_FIELD_PRAISE])

func say_door_line() -> void:
	say_any(_table[RrsAssets.MIRROR_HALL_FIELD_DOOR_LINES])

func say_sam_line() -> void:
	say_any(_table[RrsAssets.MIRROR_HALL_FIELD_SAM_LINES])

func say_reminder() -> void:
	var lists: Array = _table[RrsAssets.MIRROR_HALL_FIELD_REMINDERS]
	line_queue.start(lists[_screen.session().next_turn(REMINDER_TURNS, lists.size())])

func say_plain_line() -> void:
	say_plain_line_of(PLAIN_LINE_TURNS)

func start_music_if_quiet() -> void:
	if music_started or line_queue.is_running():
		return
	music_started = true
	_music.play(str(_table[RrsAssets.MIRROR_HALL_FIELD_MUSIC]), true)
	_screen.module.apply_music()

func stop() -> void:
	super()
	_music.stop()
