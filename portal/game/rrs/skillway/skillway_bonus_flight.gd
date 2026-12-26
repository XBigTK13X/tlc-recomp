class_name RrsSkillwayBonusFlight
extends RefCounted

enum Phase { WAITING, STANDING, FLYING, ENDING }

const STEP_MILLISECONDS = 83
const FIRST_DELAY_MILLISECONDS = 5083
const REPEAT_MILLISECONDS = 30000
const START = Vector2i(290, 100)
const SPEED_X = 8
const SPEED_Y = 4
const TOP_LIMIT = 40
const BOTTOM_LIMIT = 200
const WAIT_STEPS = 8
const SCREEN_RIGHT = 640

var position = START
var mirrored = false
var event = 0
var phase = Phase.WAITING
var catches_left: int
var time = 0
var allowed = false
var _width: int
var _first_events: int
var _ending_events: int
var _due = FIRST_DELAY_MILLISECONDS
var _appeared_at = 0
var _going_up = true
var _wait_left = 0
var _ending_step = 0

func _init(place: int, width: int, first_events: int, ending_events: int) -> void:
	catches_left = RrsSkillwayRules.bonus_catches(place)
	_width = width
	_first_events = first_events
	_ending_events = ending_events

func is_visible() -> bool:
	return phase != Phase.WAITING

func change_picture() -> void:
	allowed = true
	if is_visible():
		_vanish()

func catch_piece() -> bool:
	if not is_visible() or phase == Phase.ENDING:
		return false
	catches_left -= 1
	_vanish()
	return true

func step() -> Array[String]:
	var sounds: Array[String] = []
	time += STEP_MILLISECONDS
	match phase:
		Phase.WAITING:
			if allowed and catches_left > 0 and time >= _due:
				_appear()
				sounds.append("appear")
		Phase.STANDING:
			event += 1
			if event > _first_events:
				phase = Phase.FLYING
				_first_part_ended(sounds)
		Phase.FLYING:
			_move()
			event += 1
			if event > _first_events:
				_first_part_ended(sounds)
		Phase.ENDING:
			event += 1
			_ending_step += 1
			if _ending_step > _ending_events:
				_vanish()
	return sounds

func _appear() -> void:
	position = START
	mirrored = false
	event = 1
	phase = Phase.STANDING
	_appeared_at = time
	_going_up = true
	_wait_left = 0

func _first_part_ended(sounds: Array[String]) -> void:
	if time - _appeared_at >= REPEAT_MILLISECONDS:
		phase = Phase.ENDING
		_ending_step = 0
		event = _first_events + 1
		sounds.append("leave")
	else:
		event = 1

func _vanish() -> void:
	phase = Phase.WAITING
	event = 0
	_due = time + REPEAT_MILLISECONDS

func _move() -> void:
	if mirrored:
		position.x += SPEED_X
		if position.x + _width > SCREEN_RIGHT:
			position.x = SCREEN_RIGHT - _width
			mirrored = false
	else:
		position.x -= SPEED_X
		if position.x < 0:
			position.x = 0
			mirrored = true
	if _wait_left > 0:
		_wait_left -= 1
	elif _going_up:
		position.y -= SPEED_Y
		if position.y < TOP_LIMIT:
			_wait_left = WAIT_STEPS
			_going_up = false
	else:
		position.y += SPEED_Y
		if position.y > BOTTOM_LIMIT:
			_wait_left = WAIT_STEPS
			_going_up = true
