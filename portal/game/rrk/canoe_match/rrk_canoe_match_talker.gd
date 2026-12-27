class_name RrkCanoeMatchTalker
extends RefCounted

const START = "StartTalk"
const TALK = "Talk"
const END = "EndTalk"
const REST = "Rest"

var screen: RrkCampScreen = null
var player: RrkAnimationPlayer = null
var handle = TlcSoundPool.NO_HANDLE
var active = false
var rests_when_idle = true
var _clips: Array = []
var _start_sequence = ""
var _talk_sequence = ""
var _end_sequence = ""
var _starting = false
var _ending = false
var _done: Callable = Callable()

func _init(owner_screen: RrkCampScreen, talking_player: RrkAnimationPlayer) -> void:
	screen = owner_screen
	player = talking_player
	player.sequence_finished.connect(_on_sequence_finished)

func say(clips: Array, done: Callable = Callable(), start_sequence: String = START, talk_sequence: String = TALK, end_sequence: String = END) -> void:
	stop()
	active = true
	_clips = clips.duplicate()
	_done = done
	_start_sequence = start_sequence
	_talk_sequence = talk_sequence
	_end_sequence = end_sequence
	_starting = true
	if start_sequence == "" or not player.play_sequence(start_sequence):
		_speak()

func stop() -> void:
	if not active:
		return
	active = false
	_starting = false
	_ending = false
	_done = Callable()
	_clips.clear()
	var stopped = handle
	handle = TlcSoundPool.NO_HANDLE
	if stopped != TlcSoundPool.NO_HANDLE:
		screen.pool.stop(stopped)
	player.play_sequence(REST)

func on_sound_finished(finished_handle: int) -> void:
	if active and finished_handle == handle:
		_next()

func _speak() -> void:
	_starting = false
	handle = screen.play_clip(_clips.pop_front())
	player.play_sequence(_talk_sequence)
	if not screen.pool.is_active(handle):
		_next()

func _next() -> void:
	handle = TlcSoundPool.NO_HANDLE
	if not _clips.is_empty():
		_speak()
		return
	_ending = true
	if _end_sequence == "" or not player.play_sequence(_end_sequence):
		_finish()

func _finish() -> void:
	active = false
	_ending = false
	var done = _done
	_done = Callable()
	player.play_sequence(REST)
	if done.is_valid():
		done.call()

func _on_sequence_finished(sequence_name: String) -> void:
	if not active:
		if rests_when_idle and sequence_name != REST:
			player.play_sequence(REST)
	elif _starting:
		if sequence_name == _start_sequence:
			_speak()
	elif _ending:
		if sequence_name == _end_sequence:
			_finish()
	elif sequence_name == _talk_sequence:
		player.play_sequence(_talk_sequence)
