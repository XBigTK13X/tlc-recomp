class_name RrkEntranceQueue
extends RefCounted

var _steps: Array = []
var _current: Dictionary = {}
var _pending = 0
var _watched: Array = []

func is_busy() -> bool:
	return not _current.is_empty()

func then(callback: Callable) -> void:
	_add({"callback": callback})

func play(player: RrkAnimationPlayer, sequence_names: Array) -> void:
	together([[player, sequence_names]])

func together(chains: Array, talks: Array = []) -> void:
	var copied: Array = []
	for chain in chains:
		_watch(chain[0])
		copied.append({"player": chain[0], "names": chain[1].duplicate()})
	_add({"chains": copied, "talks": talks})

func clear() -> void:
	_steps.clear()
	_current = {}
	_pending = 0

func _watch(player: RrkAnimationPlayer) -> void:
	if not _watched.has(player):
		_watched.append(player)
		player.sequence_finished.connect(_on_finished.bind(player))

func _add(step: Dictionary) -> void:
	_steps.append(step)
	if _current.is_empty():
		_next()

func _next() -> void:
	_current = _steps.pop_front() if not _steps.is_empty() else {}
	if _current.is_empty():
		return
	var step = _current
	if step.has("callback"):
		step.callback.call()
		if is_same(_current, step):
			_next()
		return
	_pending = step.chains.size() + step.talks.size()
	for chain in step.chains:
		chain.player.visible = true
		if not chain.player.play_sequence(chain.names[0]):
			_complete(step)
	for talk in step.talks:
		talk[0].player.visible = true
		talk[0].say(talk[1], _complete.bind(step))

func _complete(step: Dictionary) -> void:
	if not is_same(_current, step):
		return
	_pending -= 1
	if _pending == 0:
		_next()

func _on_finished(sequence_name: String, player: RrkAnimationPlayer) -> void:
	if _current.is_empty() or _current.has("callback"):
		return
	var step = _current
	for chain in step.chains:
		if chain.player != player or chain.names.is_empty() or chain.names[0] != sequence_name:
			continue
		chain.names.pop_front()
		if chain.names.is_empty() or not player.play_sequence(chain.names[0]):
			_complete(step)
		return
