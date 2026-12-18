class_name RrkCampClockTalker
extends RrkEntranceTalker

const END = "EndTalk"

var _ending = false

func stop() -> void:
	_ending = false
	super()

func _finish() -> void:
	handle = TlcSoundPool.NO_HANDLE
	_ending = true
	if not player.play_sequence(END):
		_end()

func _end() -> void:
	_ending = false
	active = false
	var done = _done
	_done = Callable()
	if done.is_valid():
		done.call()

func _on_sequence_finished(sequence_name: String) -> void:
	if not _ending:
		super(sequence_name)
	elif sequence_name == END:
		_end()
