class_name RrsActivityRoomTalker
extends RrsRoomTalker

const PLAIN_LINE_TURNS = "activity_room_plain_line"

var _speech: Dictionary = {}
var _room: Dictionary = {}

static func create(screen: RrsScreen, standing_sam: RrsSam, room_visitor: RrsWorldVisitor, activity: int) -> RrsActivityRoomTalker:
	var talker = RrsActivityRoomTalker.new()
	talker.prepare(screen, standing_sam, room_visitor)
	talker._speech = screen.words().table(RrsAssets.TABLE_ROOM_SPEECH)
	talker._room = talker._speech[RrsAssets.ROOM_SPEECH_FIELD_ACTIVITIES][activity]
	return talker

func say_introduction() -> void:
	line_queue.start(_room[RrsAssets.ROOM_SPEECH_FIELD_INTRODUCTION])

func say_unfinished_line() -> void:
	say_any(_room[RrsAssets.ROOM_SPEECH_FIELD_UNFINISHED_LINES])

func say_reminder() -> void:
	say_any(_room[RrsAssets.ROOM_SPEECH_FIELD_REMINDERS])

func say_door_line() -> void:
	say_any(_room[RrsAssets.ROOM_SPEECH_FIELD_DOOR_LINES])

func say_holder_line() -> void:
	say_any(_room[RrsAssets.ROOM_SPEECH_FIELD_HOLDER_LINES])

func say_sam_line(finished: bool) -> void:
	say_any(_speech[RrsAssets.ROOM_SPEECH_FIELD_SAM_LINES_AFTER_FINISHING] if finished else _room[RrsAssets.ROOM_SPEECH_FIELD_SAM_LINES])

func say_reward() -> void:
	line_queue.start(_speech[RrsAssets.ROOM_SPEECH_FIELD_REWARD])

func say_plain_line() -> void:
	say_plain_line_of(PLAIN_LINE_TURNS)
