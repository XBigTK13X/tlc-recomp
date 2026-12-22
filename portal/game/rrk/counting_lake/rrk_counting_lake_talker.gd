class_name RrkCountingLakeTalker
extends RefCounted

const BOAT_PREFIX = "RR"

var screen: RrkCampScreen = null
var mattie: RrkCanoeMatchTalker = null
var boat: RrkCanoeMatchTalker = null
var active = false
var on_line: Callable = Callable()
var _steps: Array = []
var _done: Callable = Callable()
var _waiting_player: RrkAnimationPlayer = null
var _waiting_name = ""
var _token = 0

func _init(owner_screen: RrkCampScreen, mattie_player: RrkAnimationPlayer, boat_player: RrkAnimationPlayer) -> void:
	screen = owner_screen
	mattie = RrkCanoeMatchTalker.new(screen, mattie_player)
	boat = RrkCanoeMatchTalker.new(screen, boat_player)

static func line_step(line_name: String, outline: int = -2) -> Dictionary:
	return {"line": line_name, "outline": outline}

static func line_steps(line_names: Array) -> Array:
	var steps: Array = []
	for line_name in line_names:
		steps.append(line_step(line_name))
	return steps

static func play_step(player: RrkAnimationPlayer, sequence_name: String, also: Array = []) -> Dictionary:
	return {"player": player, "sequence": sequence_name, "also": also}

static func call_step(action: Callable) -> Dictionary:
	return {"call": action}

func run(steps: Array, done: Callable = Callable()) -> void:
	stop()
	_token += 1
	active = true
	_steps = steps.duplicate()
	_done = done
	_advance()

func stop() -> void:
	_token += 1
	_unwatch()
	active = false
	_steps.clear()
	_done = Callable()
	mattie.stop()
	boat.stop()

func on_sound_finished(finished_handle: int) -> void:
	mattie.on_sound_finished(finished_handle)
	boat.on_sound_finished(finished_handle)

func speaking() -> bool:
	return mattie.active or boat.active

func _advance() -> void:
	if not active:
		return
	if _steps.is_empty():
		_finish()
		return
	var step: Dictionary = _steps.pop_front()
	if step.has("call"):
		var token = _token
		step.call.call()
		if token == _token:
			_advance()
	elif step.has("line"):
		_speak(step)
	else:
		_play(step)

func _speak(step: Dictionary) -> void:
	var line_name: String = step.line
	if on_line.is_valid():
		on_line.call(step)
	var clip = RrkAssets.counting_lake_sound(line_name)
	var speaker = boat if line_name.begins_with(BOAT_PREFIX) else mattie
	if clip == "":
		_advance()
		return
	speaker.say([clip], _advance, "", RrkCanoeMatchTalker.TALK, "")

func _play(step: Dictionary) -> void:
	for extra in step.also:
		extra[0].play_sequence(extra[1])
	var player: RrkAnimationPlayer = step.player
	_waiting_player = player
	_waiting_name = step.sequence
	player.sequence_finished.connect(_on_sequence_finished)
	if not player.play_sequence(step.sequence):
		_unwatch()
		_advance()

func _on_sequence_finished(sequence_name: String) -> void:
	if _waiting_player == null or sequence_name != _waiting_name:
		return
	_unwatch()
	_advance()

func _unwatch() -> void:
	if _waiting_player != null and is_instance_valid(_waiting_player) and _waiting_player.sequence_finished.is_connected(_on_sequence_finished):
		_waiting_player.sequence_finished.disconnect(_on_sequence_finished)
	_waiting_player = null
	_waiting_name = ""

func _finish() -> void:
	active = false
	var done = _done
	_done = Callable()
	if done.is_valid():
		done.call()
