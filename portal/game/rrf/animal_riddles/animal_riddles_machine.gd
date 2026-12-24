class_name RrfAnimalRiddlesMachine
extends RefCounted

const LINE_COUNT = 3
const COLUMN_COUNT = 4
const SPEED = 4
const RUSH_SPEED = 26
const LINE_DIRECTIONS = [1, -1, 1]
const LINE_FRAME_COUNT = 23
const ENTRY_BOX = Vector2i(-100, 274)
const ENTRY_LEFT = -50
const ENTRY_RIGHT = 50
const SCREEN_RIGHT = 639
const FLAP_LEFT = 161
const FLAP_WIDTH = 44
const COLUMN_STEP = 108
const LINE_SLANT = 42
const REACH = 20
const LOCK_TICKS = 7
const FIRST_HOLLOW = 228
const HOLLOW_STEP = 105
const HOLLOW_HIGHEST_REST = 51
const LOG_DRIFT = 8
const CLAW_DOWN_STEP = 10
const CLAW_GRAB_STEP = 15
const CLAW_GONE_STEP = 21
const CLAW_DROP = 34

var _boxes: Array[Rect2i] = []
var _line_throw: Array = []
var _log_throw: Array = []
var _animals: Array[RrfAnimalRiddlesAnimal] = []
var _locks: Array[int] = []
var _line_frames: Array[int] = []
var _speed = SPEED
var _last_launched = 0

static func create(boxes: Array[Rect2i], line_throw: Array, log_throw: Array) -> RrfAnimalRiddlesMachine:
	var machine = RrfAnimalRiddlesMachine.new()
	machine._boxes = boxes
	machine._line_throw = line_throw
	machine._log_throw = log_throw
	machine.load_animals([])
	return machine

func load_animals(animals_to_load: Array[Dictionary]) -> void:
	_animals.clear()
	for entry in animals_to_load:
		var loaded = RrfAnimalRiddlesAnimal.new()
		loaded.animal = entry["animal"]
		loaded.fits = entry["fits"]
		loaded.width = _boxes[loaded.animal].size.x
		_animals.append(loaded)
	_locks.resize(COLUMN_COUNT)
	_locks.fill(0)
	_line_frames.resize(LINE_COUNT)
	_line_frames.fill(0)
	_speed = SPEED
	_last_launched = 0

func animals() -> Array[RrfAnimalRiddlesAnimal]:
	return _animals

func tick(launches: bool) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	if launches:
		_launch(events)
	for line in LINE_COUNT:
		_line_frames[line] = posmod(_line_frames[line] + _speed * LINE_DIRECTIONS[line], LINE_FRAME_COUNT)
	for place in _animals.size():
		_advance(place, events)
	for column in COLUMN_COUNT:
		_locks[column] = maxi(0, _locks[column] - 1)
	_hide_off_screen()
	return events

func press(column: int) -> Dictionary:
	var opened: Array[int] = []
	var threw: Array[int] = []
	var pressed = {"opened": opened, "threw": threw}
	if _locks[column] > 0:
		return pressed
	var threw_below = false
	for line in LINE_COUNT:
		var edge = FLAP_LEFT + COLUMN_STEP * column - LINE_SLANT * line
		var opens = threw_below or not _is_blocked(line - 1, edge + LINE_SLANT)
		threw_below = false
		if not opens:
			continue
		opened.append(line)
		var place = _first_in_reach(line, edge)
		if place < 0:
			continue
		var thrown = _animals[place]
		thrown.line = line - 1
		thrown.throw_step = 0
		thrown.column = column
		threw.append(place)
		threw_below = true
	_locks[column] = LOCK_TICKS
	return pressed

func line_frame(line: int) -> int:
	return _line_frames[line]

func claw(column: int) -> Dictionary:
	for held in _animals:
		if held.column != column or held.claw_step < CLAW_DOWN_STEP:
			continue
		if held.claw_step < CLAW_GRAB_STEP:
			return {"frame": 0, "drop": CLAW_DROP * (held.claw_step - CLAW_GRAB_STEP + 1)}
		return {"frame": 1, "drop": CLAW_DROP * (CLAW_GRAB_STEP - held.claw_step)}
	return {}

func is_solved() -> bool:
	return _count_found() == RrfAnimalRiddlesRules.RIGHT_ON_BOARD

func rush() -> void:
	_speed = RUSH_SPEED

func shift_log(amount: int) -> void:
	for resting in _animals:
		if resting.line == RrfAnimalRiddlesAnimal.LOG_LINE and resting.fits:
			resting.position.x += amount

func _count_found() -> int:
	return _animals.filter(func(other): return other.fits and other.line == RrfAnimalRiddlesAnimal.LOG_LINE and other.throw_step < 0).size()

func _launch(events: Array[Dictionary]) -> void:
	var entry_taken = _animals.any(func(other): return other.line == RrfAnimalRiddlesAnimal.ENTRY_LINE and other.touches(ENTRY_LEFT, ENTRY_RIGHT))
	if entry_taken or _animals.is_empty():
		return
	for offset in range(1, _animals.size()):
		var place = (_last_launched + offset) % _animals.size()
		var waiting = _animals[place]
		if waiting.is_shown():
			continue
		waiting.line = RrfAnimalRiddlesAnimal.ENTRY_LINE
		waiting.position = ENTRY_BOX + _boxes[waiting.animal].position
		_last_launched = place
		events.append({"event": "launched", "place": place})
		return

func _advance(place: int, events: Array[Dictionary]) -> void:
	var moving = _animals[place]
	if moving.claw_step >= 0:
		_advance_claw(place, events)
	elif moving.throw_step >= 0:
		_advance_throw(place, events)
	elif moving.is_riding():
		moving.position.x += _speed * LINE_DIRECTIONS[moving.line]

func _advance_throw(place: int, events: Array[Dictionary]) -> void:
	var thrown = _animals[place]
	var step = thrown.throw_step
	var to_log = thrown.line == RrfAnimalRiddlesAnimal.LOG_LINE
	var table: Array = _log_throw if to_log else _line_throw
	var move = Vector2i(int(table[step][0]), int(table[step][1]))
	if to_log:
		var steps_left = table.size() - step
		var rest = (thrown.center() + LOG_DRIFT * steps_left - FIRST_HOLLOW) % HOLLOW_STEP
		if rest > HOLLOW_HIGHEST_REST:
			rest -= HOLLOW_STEP
		move.x -= rest / steps_left
	thrown.position += move
	thrown.throw_step += 1
	if thrown.throw_step < table.size():
		return
	thrown.throw_step = -1
	if not to_log:
		events.append({"event": "landed", "place": place})
	elif thrown.fits:
		events.append({"event": "found", "place": place, "order": _count_found() - 1})
	else:
		thrown.claw_step = 0
		events.append({"event": "refused", "place": place})

func _advance_claw(place: int, events: Array[Dictionary]) -> void:
	var held = _animals[place]
	held.claw_step += 1
	if held.claw_step == CLAW_DOWN_STEP:
		events.append({"event": "claw_down", "place": place})
	if held.claw_step > CLAW_GRAB_STEP and held.claw_step < CLAW_GONE_STEP:
		held.position.y -= CLAW_DROP
	if held.claw_step == CLAW_GRAB_STEP + 1:
		events.append({"event": "claw_up", "place": place})
	if held.claw_step == CLAW_GONE_STEP:
		held.hide()
		events.append({"event": "gone", "place": place})

func _hide_off_screen() -> void:
	for moving in _animals:
		if not moving.is_shown():
			continue
		var past_left = moving.position.x + moving.width < 0 and moving.line != RrfAnimalRiddlesAnimal.ENTRY_LINE
		if past_left or moving.position.x > SCREEN_RIGHT:
			moving.hide()

func _is_blocked(line: int, edge: int) -> bool:
	return _animals.any(func(other): return other.line == line and other.touches(edge, edge + FLAP_WIDTH))

func _first_in_reach(line: int, edge: int) -> int:
	for place in _animals.size():
		var riding = _animals[place]
		if riding.line == line and riding.center() >= edge - REACH and riding.center() < edge + FLAP_WIDTH + REACH:
			return place
	return -1
