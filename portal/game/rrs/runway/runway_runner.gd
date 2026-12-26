class_name RrsRunwayRunner
extends RefCounted

const FIRST_EVENT = 1
const RUN_COMMAND_EVENT = 7
const FIRST_JUMP_EVENT = 8
const JUMP_COMMAND_EVENT = 14
const PASSED_RUNNING = [3, 6]
const PASSED_STUMBLING = [2, 5]
const STUMBLE_COUNT = 6
const RIGHTMOST_LANE = 2

var lane: int = 1
var event: int = 0
var is_airborne: bool = false
var _stumbles_left: int = 0
var _is_sound_pending: bool = false

func stumble() -> void:
	_stumbles_left = STUMBLE_COUNT
	_is_sound_pending = true

func step(left: bool, right: bool, jump: bool) -> bool:
	_steer(left, right)
	if event == 0:
		event = FIRST_EVENT
		return false
	if is_airborne:
		_fly(jump)
		return false
	return _run(jump)

func _steer(left: bool, right: bool) -> void:
	if left and not right:
		lane = maxi(lane - 1, 0)
	elif right and not left:
		lane = mini(lane + 1, RIGHTMOST_LANE)

func _fly(jump: bool) -> void:
	if event + 1 < JUMP_COMMAND_EVENT:
		event += 1
	elif jump:
		_take_off()
	else:
		is_airborne = false
		event = FIRST_EVENT

func _run(jump: bool) -> bool:
	var next = event + 1
	var is_sound_due = false
	if _stumbles_left == 0:
		if next in PASSED_RUNNING:
			next += 1
	elif next in PASSED_STUMBLING:
		next += 1
		_stumbles_left -= 1
		is_sound_due = _is_sound_pending
		_is_sound_pending = false
	if jump:
		_take_off()
	else:
		event = FIRST_EVENT if next >= RUN_COMMAND_EVENT else next
	return is_sound_due

func _take_off() -> void:
	is_airborne = true
	event = FIRST_JUMP_EVENT
	_stumbles_left = 0
	_is_sound_pending = false
