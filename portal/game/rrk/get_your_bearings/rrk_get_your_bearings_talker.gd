class_name RrkGetYourBearingsTalker
extends RefCounted

signal line_started(clip: String)

var screen: RrkCampScreen = null
var handle = TlcSoundPool.NO_HANDLE
var active = false
var current: Dictionary = {}
var _queue: Array = []
var _done: Callable = Callable()
var _gesturing = false

static func line(player: RrkAnimationPlayer, talk: String, clip: String = "", rest: String = "", gesture: String = "") -> Dictionary:
	return {"player": player, "talk": talk, "clip": clip, "rest": rest, "gesture": gesture}

func _init(owner_screen: RrkCampScreen) -> void:
	screen = owner_screen

func watch(player: RrkAnimationPlayer) -> void:
	player.sequence_finished.connect(_on_sequence_finished.bind(player))

func say(lines: Array, done: Callable = Callable()) -> void:
	stop()
	active = true
	_queue = lines.duplicate()
	_done = done
	screen.set_locked(true)
	_next()

func stop() -> void:
	if not active:
		return
	active = false
	_done = Callable()
	_queue.clear()
	var stopped = handle
	handle = TlcSoundPool.NO_HANDLE
	if stopped != TlcSoundPool.NO_HANDLE:
		screen.pool.stop(stopped)
	_rest()

func on_sound_finished(finished_handle: int) -> void:
	if active and finished_handle == handle:
		_end_line()

func on_tick() -> void:
	if active and handle != TlcSoundPool.NO_HANDLE and not screen.pool.is_active(handle):
		_end_line()

func _next() -> void:
	handle = TlcSoundPool.NO_HANDLE
	if _queue.is_empty():
		_finish()
		return
	current = _queue.pop_front()
	_gesturing = current.gesture != ""
	line_started.emit(current.clip)
	if _gesturing and current.player.play_sequence(current.gesture):
		return
	_talk()

func _talk() -> void:
	_gesturing = false
	var playing = current.player != null and current.player.play_sequence(current.talk)
	if current.clip != "":
		handle = screen.play_clip(current.clip)
		if not screen.pool.is_active(handle):
			_end_line()
	elif not playing:
		_end_line()

func _end_line() -> void:
	handle = TlcSoundPool.NO_HANDLE
	_rest()
	_next()

func _rest() -> void:
	if not current.is_empty() and current.player != null and current.rest != "":
		current.player.play_sequence(current.rest)
	current = {}

func _finish() -> void:
	active = false
	var done = _done
	_done = Callable()
	screen.set_locked(false)
	if done.is_valid():
		done.call()

func _on_sequence_finished(sequence_name: String, player: RrkAnimationPlayer) -> void:
	if not active or current.is_empty() or current.player != player:
		return
	if _gesturing:
		if sequence_name == current.gesture:
			_talk()
	elif sequence_name != current.talk:
		return
	elif handle == TlcSoundPool.NO_HANDLE:
		_end_line()
	else:
		player.play_sequence(current.talk)
