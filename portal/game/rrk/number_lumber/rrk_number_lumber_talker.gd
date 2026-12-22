class_name RrkNumberLumberTalker
extends RefCounted

var screen: RrkCampScreen = null
var player: RrkAnimationPlayer = null
var rest_sequence = ""
var handle = TlcSoundPool.NO_HANDLE
var active = false
var _steps: Array = []
var _sequence = ""
var _done: Callable = Callable()

static func step(sequence_name: String, clip: String = "") -> Dictionary:
	return {"sequence": sequence_name, "clip": clip}

func _init(owner_screen: RrkCampScreen, talking_player: RrkAnimationPlayer, resting_sequence: String) -> void:
	screen = owner_screen
	player = talking_player
	rest_sequence = resting_sequence
	player.sequence_finished.connect(_on_sequence_finished)

func perform(steps: Array, done: Callable = Callable()) -> void:
	stop()
	active = true
	player.visible = true
	_steps = steps.duplicate()
	_done = done
	_next()

func stop() -> void:
	if not active:
		return
	active = false
	_done = Callable()
	_steps.clear()
	var stopped = handle
	handle = TlcSoundPool.NO_HANDLE
	if stopped != TlcSoundPool.NO_HANDLE:
		screen.pool.stop(stopped)
	player.play_sequence(rest_sequence)

func on_sound_finished(finished_handle: int) -> void:
	if active and finished_handle == handle:
		_next()

func on_tick() -> void:
	if active and handle != TlcSoundPool.NO_HANDLE and not screen.pool.is_active(handle):
		_next()

func _next() -> void:
	handle = TlcSoundPool.NO_HANDLE
	if _steps.is_empty():
		_finish()
		return
	var next_step: Dictionary = _steps.pop_front()
	_sequence = next_step.sequence
	var playing = player.play_sequence(_sequence)
	if next_step.clip != "":
		handle = screen.play_clip(next_step.clip)
		if not screen.pool.is_active(handle):
			_next()
	elif not playing:
		_next()

func _finish() -> void:
	active = false
	var done = _done
	_done = Callable()
	player.play_sequence(rest_sequence)
	if done.is_valid():
		done.call()

func _on_sequence_finished(sequence_name: String) -> void:
	if not active:
		if sequence_name != rest_sequence:
			player.play_sequence(rest_sequence)
	elif sequence_name != _sequence:
		return
	elif handle == TlcSoundPool.NO_HANDLE:
		_next()
	else:
		player.play_sequence(_sequence)
