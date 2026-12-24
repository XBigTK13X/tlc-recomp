class_name RrfPicturePaintingRules
extends RefCounted

const NOTHING = -1
const STAMP = -2
const THIN = 0
const THICK = 1
const BUCKET = 2
const ERASER = 3
const SLOT_COUNT = 4
const COLOR_COUNT = 8
const STAMP_COUNT = 11
const FIRST_COLOR = 5
const WHITE = 253
const FIRST_COLOR_INDEX = 184
const TINT_INDEX = 250
const TIP_INDEX = 181
const RUB_LEFT = 0
const RUB_RIGHT = 1
const BUCKET_POINT = Vector2i(3, 77)
const FILL_CHOICES = 3

var _random_pick: RrfRandomPick
var _slot = 0
var _held = NOTHING
var _color = FIRST_COLOR
var _stamp = 0
var _saw_empty_slot = false
var _changed_slot = false
var _has_picture = false
var _is_painted_on = false
var _has_new_paint = false
var _rub_x = 0
var _rub_direction = NOTHING
var _fill_order: Array[int] = []
var _fill_place = 0

static func create(random_pick: RrfRandomPick, saw_empty_slot: bool = false) -> RrfPicturePaintingRules:
	var rules = RrfPicturePaintingRules.new()
	rules._random_pick = random_pick
	rules._saw_empty_slot = saw_empty_slot
	return rules

static func hand_offset(thing: int, size: Vector2i) -> Vector2i:
	match thing:
		BUCKET:
			return BUCKET_POINT
		ERASER:
			return size
		STAMP:
			return size / 2
	return Vector2i.ZERO

func open_slot(slot_index: int, has_picture: bool) -> void:
	_slot = slot_index
	_has_picture = has_picture
	_is_painted_on = false
	_has_new_paint = false
	if not has_picture:
		_saw_empty_slot = true

func change_slot(slot_index: int, has_picture: bool) -> bool:
	if slot_index == _slot:
		return false
	open_slot(slot_index, has_picture)
	_changed_slot = true
	return true

func slot() -> int:
	return _slot

func held() -> int:
	return _held

func color() -> int:
	return _color

func stamp() -> int:
	return _stamp

func saw_empty_slot() -> bool:
	return _saw_empty_slot

func changed_slot() -> bool:
	return _changed_slot

func press_holder(thing: int) -> int:
	if _held != NOTHING:
		return put_back()
	_held = thing
	return NOTHING

func put_back() -> int:
	var returned = _held
	_held = NOTHING
	return returned

func choose_color(color_index: int) -> bool:
	if color_index == _color:
		return false
	_color = color_index
	return true

func turn_stamp(step: int) -> bool:
	if _held == STAMP:
		return false
	_stamp = posmod(_stamp + step, STAMP_COUNT)
	return true

func ink() -> int:
	return WHITE if _held == ERASER else FIRST_COLOR_INDEX + _color

func use_on_canvas() -> bool:
	if _held == NOTHING:
		return false
	_is_painted_on = true
	return true

func note_canvas(is_empty: bool) -> void:
	_has_new_paint = _is_painted_on and not is_empty

func saves(is_empty: bool) -> bool:
	return _is_painted_on and (not is_empty or _has_picture)

func counts_round() -> bool:
	return _has_new_paint and _saw_empty_slot

func note_counted() -> void:
	_has_new_paint = false
	_is_painted_on = false

func takes_paint() -> bool:
	if _fill_order.is_empty():
		_fill_order = _shuffled_fill_order()
	var choice = _fill_order[_fill_place]
	_fill_place = (_fill_place + 1) % FILL_CHOICES
	return choice != 0

func rub(pointer_x: int) -> int:
	var is_first = _rub_direction == NOTHING
	if pointer_x == _rub_x and not is_first:
		return NOTHING
	var direction = RUB_RIGHT if pointer_x > _rub_x else RUB_LEFT
	var is_turn = direction != _rub_direction
	_rub_x = pointer_x
	_rub_direction = direction
	return direction if is_turn else NOTHING

func begin_rub(pointer_x: int) -> int:
	var sounded = rub(pointer_x)
	_rub_direction = NOTHING
	return sounded

func _shuffled_fill_order() -> Array[int]:
	var order: Array[int] = []
	for choice in FILL_CHOICES:
		order.insert(_random_pick.random.randi_range(0, order.size()), choice)
	return order
