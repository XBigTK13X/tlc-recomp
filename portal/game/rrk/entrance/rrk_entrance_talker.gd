class_name RrkEntranceTalker
extends RefCounted

const START = "StartTalk"
const TALK = "Talk"
const REST = "Rest"

var screen: RrkCampScreen = null
var player: RrkAnimationPlayer = null
var handle = TlcSoundPool.NO_HANDLE
var active = false
var talk_name = TALK
var rest_name = REST
var start_name = START
var _clip = ""
var _starting = false
var _done: Callable = Callable()

func _init(owner_screen: RrkCampScreen, talking_player: RrkAnimationPlayer, talking: String = TALK, resting: String = REST, starting: String = START) -> void:
	screen = owner_screen
	talk_name = talking
	rest_name = resting
	start_name = starting
	player = talking_player
	player.sequence_finished.connect(_on_sequence_finished)

func say(clip: String, done: Callable = Callable()) -> void:
	stop()
	active = true
	_clip = clip
	_done = done
	_starting = true
	if not player.play_sequence(start_name):
		_speak()

func stop() -> void:
	if not active:
		return
	active = false
	_starting = false
	_done = Callable()
	var stopped = handle
	handle = TlcSoundPool.NO_HANDLE
	if stopped != TlcSoundPool.NO_HANDLE:
		screen.pool.stop(stopped)
	player.play_sequence(rest_name)

func on_sound_finished(finished_handle: int) -> void:
	if active and not _starting and finished_handle == handle:
		_finish()

func _speak() -> void:
	_starting = false
	handle = screen.play_clip(_clip)
	player.play_sequence(talk_name)
	if not screen.pool.is_active(handle):
		_finish()

func _finish() -> void:
	handle = TlcSoundPool.NO_HANDLE
	active = false
	var done = _done
	_done = Callable()
	player.play_sequence(rest_name)
	if done.is_valid():
		done.call()

func _on_sequence_finished(sequence_name: String) -> void:
	if not active:
		return
	if _starting and sequence_name == start_name:
		_speak()
	elif not _starting and sequence_name == talk_name:
		player.play_sequence(talk_name)
