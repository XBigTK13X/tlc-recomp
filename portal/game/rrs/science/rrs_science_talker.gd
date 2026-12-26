class_name RrsScienceTalker
extends RefCounted

const IDLE_MILLISECONDS = 60000
const CUE_BUTTONS_OFF = "buttons_off"
const CUE_BUTTONS_ON = "buttons_on"

var line_queue: RrsLineQueue = null
var opening_due = true
var help_due = false
var turn = 0
var idle_milliseconds = 0
var music_started = false
var music_key = ""
var reading_key = ""
var reading_handle = TlcSoundPool.NO_HANDLE
var _screen: RrsScreen = null
var _table: Dictionary = {}
var _level = 0
var _board: RrsScienceBoard = null
var _music: TlcMusicPlayer = null

static func create(screen: RrsScreen, table: Dictionary, level: int, board: RrsScienceBoard) -> RrsScienceTalker:
	var talker = RrsScienceTalker.new()
	talker._screen = screen
	talker._table = table
	talker._level = level
	talker._board = board
	talker.music_key = str(table[RrsAssets.SCIENCE_FIELD_LEVELS][level].music)
	talker.line_queue = RrsLineQueue.create(screen, talker._take_cue, talker._is_cue_busy, talker._talker)
	talker.line_queue.ended.connect(talker._on_list_ended)
	talker._music = screen.module.host.use_music_player()
	talker._music.stop()
	talker._music.seamless_loops = true
	return talker

func start_due() -> void:
	if opening_due or help_due:
		_start_next_list()

func advance(milliseconds: int) -> void:
	line_queue.advance(milliseconds)
	_check_music()

func count_idle(milliseconds: int) -> void:
	if is_listing():
		return
	idle_milliseconds += milliseconds
	if idle_milliseconds < IDLE_MILLISECONDS:
		return
	restart_idle()
	stop_reading()
	_start_next_list()

func restart_idle() -> void:
	idle_milliseconds = 0

func is_listing() -> bool:
	return opening_due or help_due or line_queue.is_running() or line_queue.is_suspended()

func is_reading() -> bool:
	return reading_key != "" and _screen.module.host.sound_pool.is_active(reading_handle)

func interrupt() -> void:
	restart_idle()
	stop_reading()
	if not is_listing():
		return
	opening_due = false
	help_due = false
	line_queue.stop()
	line_queue.drop_suspended()
	_board.ready()
	_board.close_helper()

func request_help() -> void:
	interrupt()
	help_due = true
	_board.open_helper()

func read_passage(section: int) -> void:
	interrupt()
	reading_key = str(_table[RrsAssets.SCIENCE_FIELD_READINGS][_level][section - 1])
	reading_handle = _screen.play_sound(reading_key, TlcSoundChannel.Category.SPEECH)

func stop_reading() -> void:
	if reading_key != "":
		_screen.stop_sound_key(reading_key)
	reading_key = ""
	reading_handle = TlcSoundPool.NO_HANDLE

func suspend() -> void:
	stop_reading()
	line_queue.suspend()

func resume() -> void:
	line_queue.resume()

func stop() -> void:
	stop_reading()
	line_queue.stop()
	line_queue.drop_suspended()
	_music.stop()

func _start_next_list() -> void:
	opening_due = false
	help_due = false
	var field = RrsAssets.SCIENCE_FIELD_SHORT_LINES if RrsScienceRules.is_short(turn) else RrsAssets.SCIENCE_FIELD_LONG_LINES
	turn += 1
	line_queue.start(_table[field][_level])

func _on_list_ended() -> void:
	restart_idle()
	_board.close_helper()

func _check_music() -> void:
	if music_started or is_listing():
		return
	music_started = true
	_music.play(music_key, true)
	_screen.module.apply_music()

func _take_cue(cue: String) -> void:
	match cue:
		CUE_BUTTONS_OFF:
			_board.dim()
		CUE_BUTTONS_ON:
			_board.ready()
			_board.close_helper()

func _is_cue_busy() -> bool:
	return false

func _talker(_speaker: String) -> Dictionary:
	return {"actor": null}
