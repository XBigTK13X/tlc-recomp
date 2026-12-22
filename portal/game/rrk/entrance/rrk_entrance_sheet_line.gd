class_name RrkEntranceSheetLine
extends RefCounted

var player: RrkAnimationPlayer = null
var sequence_name = ""
var active = false
var _clip = ""
var _animated = false
var _heard = false
var _done: Callable = Callable()

func _init(speaking_player: RrkAnimationPlayer, sequence: String) -> void:
	player = speaking_player
	sequence_name = sequence
	player.sequence_finished.connect(_on_sequence_finished)

func say(clip: String, done: Callable = Callable()) -> void:
	active = true
	_clip = clip
	_done = done
	_animated = false
	_heard = false
	if not player.play_sequence(sequence_name):
		_animated = true
		_heard = true
		_complete()

func stop() -> void:
	active = false
	_done = Callable()

func on_clip_finished(key: String) -> void:
	if active and key == _clip:
		_heard = true
		_complete()

func _on_sequence_finished(finished_name: String) -> void:
	if active and finished_name == sequence_name:
		_animated = true
		_complete()

func _complete() -> void:
	if not (_animated and _heard):
		return
	active = false
	var done = _done
	_done = Callable()
	if done.is_valid():
		done.call()
