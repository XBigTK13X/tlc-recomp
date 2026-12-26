class_name RrsJournalTalker
extends RefCounted

const IDLE_MILLISECONDS = 60000
const FIRST_GATE_MILLISECONDS = 125
const REGION_ROTATION = "journal_region_%d"
const SOUND_STEP = "sound"

var line_queue: RrsLineQueue = null
var first_list: Array = []
var help_due = false
var turn = 0
var idle_milliseconds = 0
var elapsed_milliseconds = 0
var last_region_start = FIRST_GATE_MILLISECONDS
var music_started = false
var music_key = ""
var _screen: RrsScreen = null
var _reminders: Array = []
var _region_lines: Array = []
var _board: RrsJournalBoard = null
var _music: TlcMusicPlayer = null

static func create(screen: RrsScreen, table: Dictionary, level: int, board: RrsJournalBoard, is_kept: bool) -> RrsJournalTalker:
	var talker = RrsJournalTalker.new()
	talker._screen = screen
	talker._board = board
	talker._reminders = table[RrsAssets.JOURNAL_FIELD_REMINDERS][level]
	talker._region_lines = table[RrsAssets.JOURNAL_FIELD_REGION_LINES]
	talker.first_list = table[RrsAssets.JOURNAL_FIELD_RETURN_LINES] if is_kept else table[RrsAssets.JOURNAL_FIELD_INTRODUCTIONS][level]
	talker.music_key = str(table[RrsAssets.JOURNAL_FIELD_LEVELS][level].music)
	talker.line_queue = RrsLineQueue.create(screen, talker._take_cue, talker._is_cue_busy, talker._talker)
	talker.line_queue.ended.connect(talker._on_list_ended)
	talker._music = screen.module.host.use_music_player()
	talker._music.stop()
	talker._music.seamless_loops = true
	return talker

func advance(milliseconds: int) -> void:
	elapsed_milliseconds += milliseconds
	_start_due()
	line_queue.advance(milliseconds)
	_check_music()
	_count_idle(milliseconds)

func is_listing() -> bool:
	return not first_list.is_empty() or help_due or line_queue.is_running()

func interrupt() -> void:
	idle_milliseconds = 0
	first_list = []
	help_due = false
	line_queue.stop()
	_board.hide_marker()

func request_help() -> void:
	interrupt()
	help_due = true

func is_region_ready() -> bool:
	return RrsJournalRules.region_ready(elapsed_milliseconds, last_region_start)

func say_region(region: int) -> void:
	interrupt()
	var keys: Array = _region_lines[region - 1]
	var key = str(keys[_screen.session().next_turn(REGION_ROTATION % region, keys.size())])
	last_region_start = elapsed_milliseconds
	_board.show_marker(region)
	line_queue.start([{SOUND_STEP: key}])

func stop() -> void:
	interrupt()
	_music.stop()

func _start_due() -> void:
	if not first_list.is_empty():
		var steps = first_list
		first_list = []
		line_queue.start(steps)
	elif help_due:
		help_due = false
		_start_reminder()

func _start_reminder() -> void:
	var steps: Array = _reminders[RrsJournalRules.reminder_turn(turn)]
	turn += 1
	line_queue.start(steps)

func _count_idle(milliseconds: int) -> void:
	if is_listing():
		return
	idle_milliseconds += milliseconds
	if idle_milliseconds < IDLE_MILLISECONDS:
		return
	idle_milliseconds = 0
	_board.hide_marker()
	_start_reminder()

func _on_list_ended() -> void:
	idle_milliseconds = 0
	_board.hide_marker()

func _check_music() -> void:
	if music_started or is_listing():
		return
	music_started = true
	_music.play(music_key, true)
	_screen.module.apply_music()

func _take_cue(_cue: String) -> void:
	pass

func _is_cue_busy() -> bool:
	return false

func _talker(_speaker: String) -> Dictionary:
	return {"actor": null}
