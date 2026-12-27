class_name RrsEmailTalker
extends RefCounted

const IDLE_MILLISECONDS = 60000
const SOUND_STEP = "sound"
const TALK_OFFSET = 1
const TALK_REST = 1

var line_queue: RrsLineQueue = null
var figure: RrsEmailFigure = null
var pending: Array = []
var last_entry = -1
var idle_milliseconds = 0
var music_due = false
var music_started = false
var music_key = ""
var _screen: RrsScreen = null
var _table: Dictionary = {}
var _level = 0
var _music: TlcMusicPlayer = null

static func create(screen: RrsScreen, table: Dictionary, level: int, board: RrsEmailBoard, is_returning: bool) -> RrsEmailTalker:
	var talker = RrsEmailTalker.new()
	talker._screen = screen
	talker._table = table
	talker._level = level
	talker.music_key = str(table[RrsAssets.EMAIL_FIELD_LEVELS][level][RrsAssets.EMAIL_FIELD_MUSIC])
	talker.figure = RrsEmailFigure.create(screen, board)
	talker.line_queue = RrsLineQueue.create(screen, talker.figure.take_cue, talker._is_busy, talker._talker)
	talker.line_queue.ended.connect(talker._on_list_ended)
	talker.figure.replaced.connect(talker.line_queue.forget_actor)
	talker._music = screen.module.host.use_music_player()
	talker._music.stop()
	talker._music.seamless_loops = true
	var field = RrsAssets.EMAIL_FIELD_RETURN_LINES if is_returning else RrsAssets.EMAIL_FIELD_INTRODUCTIONS
	talker.pending = table[field][level]
	return talker

func advance(milliseconds: int) -> void:
	_start_pending()
	line_queue.advance(milliseconds)
	_check_music()
	_count_idle(milliseconds)

func is_listing() -> bool:
	return not pending.is_empty() or line_queue.is_running()

func cut() -> void:
	pending = []
	line_queue.stop()
	figure.dismiss()
	music_due = true

func interrupt() -> void:
	idle_milliseconds = 0
	cut()

func say(steps: Array) -> void:
	interrupt()
	pending = steps

func say_line(sound_key: String) -> void:
	say([{SOUND_STEP: sound_key}])

func say_reminder() -> void:
	say(_table[RrsAssets.EMAIL_FIELD_REMINDER])

func say_help() -> void:
	_say_next(RrsAssets.EMAIL_FIELD_HELP_LINES)

func say_helper() -> void:
	_say_next(RrsAssets.EMAIL_FIELD_HELPER_LINES)

func say_wrong(side: String) -> void:
	say_line(str(_table[RrsAssets.EMAIL_FIELD_WRONG_LINES][_level][side]))

func say_incomplete(choice: int) -> void:
	say_line(str(_table[RrsAssets.EMAIL_FIELD_INCOMPLETE_LINES][choice]))

func say_verdict(is_sensible: bool) -> void:
	say(_table[RrsAssets.EMAIL_FIELD_VERDICTS][int(is_sensible)])

func stop() -> void:
	cut()
	_music.stop()

func _say_next(field: String) -> void:
	var lists: Array = _table[field][_level]
	last_entry = RrsEmailRules.next_entry(last_entry, lists.size())
	say(lists[last_entry])

func _start_pending() -> void:
	if pending.is_empty() or figure.is_present():
		return
	var steps = pending
	pending = []
	line_queue.start(steps)

func _count_idle(milliseconds: int) -> void:
	if is_listing():
		return
	idle_milliseconds += milliseconds
	if idle_milliseconds < IDLE_MILLISECONDS:
		return
	_say_next(RrsAssets.EMAIL_FIELD_IDLE_LINES)

func _on_list_ended() -> void:
	idle_milliseconds = 0
	music_due = true

func _check_music() -> void:
	if music_started or not music_due:
		return
	music_started = true
	_music.play(music_key, true)
	_screen.module.apply_music()

func _is_busy() -> bool:
	var handle = _screen.module.sound_handles.get(RrsAssets.EMAIL_PLACED_SOUND, TlcSoundPool.NO_HANDLE)
	return figure.is_busy() or (handle != TlcSoundPool.NO_HANDLE and _screen.module.host.sound_pool.is_active(handle))

func _talker(speaker: String) -> Dictionary:
	if speaker == RrsLineQueue.CUE_SAM:
		return {"actor": null}
	return {"actor": figure.talk_actor, "offset": TALK_OFFSET, "rest": TALK_REST}
