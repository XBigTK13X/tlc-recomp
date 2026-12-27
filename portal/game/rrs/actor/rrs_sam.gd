class_name RrsSam
extends RefCounted

enum Motion { NONE, DROP, WALK, JUMP, LEAP, CROUCH }

const SHEETS = {Motion.DROP: RrsAssets.SAM_START_SHEET, Motion.WALK: RrsAssets.SAM_WALK_SHEET, Motion.JUMP: RrsAssets.SAM_JUMP_SHEET, Motion.LEAP: RrsAssets.SAM_LEAP_SHEET, Motion.CROUCH: RrsAssets.SAM_CROUCH_SHEET}
const START_POSITION = Vector2i(280, 300)
const WIDTH = 84
const HEIGHT = 161
const LAYER = 100
const HEAD_LAYER = 101
const BODY_FIRST_EVENT = 2
const BODY_LAST_EVENT = 12
const HEAD_REST_EVENT = 2
const HEAD_BLINK_EVENT = 3
const HEAD_REST_STEPS = 10
const MOUTH_OFFSET = 2
const EVENT_HOLD = -4
const EVENT_CALLBACK = -500
const EVENT_HELD_BRANCH = -505
const EVENT_CONTINUE = -507
const CALLBACK_END = 100

var position = START_POSITION
var facing_left = false
var motion = Motion.NONE
var crouch_held = false
var talking = false
var head: TlcActor = null
var body: TlcActor = null
var mover: TlcActor = null
var _screen: TlcScreen = null
var _is_fresh = false
var _head_steps = HEAD_REST_STEPS
var _started_x = 0

static func create(screen: TlcScreen, head_sheet: String = RrsAssets.SAM_HEAD_SHEET) -> RrsSam:
	var sam = RrsSam.new()
	sam._screen = screen
	sam.body = screen.create_actor(RrsAssets.SAM_BODY_SHEET, LAYER)
	sam.head = screen.create_actor(head_sheet, HEAD_LAYER)
	sam.mover = screen.create_actor(RrsAssets.SAM_START_SHEET, LAYER)
	return sam

func drop_in() -> void:
	_start(Motion.DROP)

func walk() -> void:
	_start(Motion.WALK)

func jump() -> void:
	_start(Motion.JUMP)

func leap() -> void:
	_start(Motion.LEAP)

func crouch() -> void:
	crouch_held = true
	_start(Motion.CROUCH)

func is_ready() -> bool:
	return motion == Motion.NONE

func face(left: bool) -> void:
	if left == facing_left:
		return
	facing_left = left
	if is_ready():
		_stand(body.event_index, head.event_index)

func step() -> void:
	if motion == Motion.NONE:
		_step_standing()
	elif _is_fresh:
		_is_fresh = false
	else:
		_step_motion()

func finish() -> void:
	if motion == Motion.NONE:
		return
	var shown = _bounds(mover)
	var stand_x = shown.position.x
	if not facing_left and stand_x < _started_x:
		stand_x = shown.end.x - WIDTH
	stand_at(Vector2i(stand_x, position.y), facing_left)

func stand_at(corner: Vector2i, left: bool) -> void:
	position = corner
	facing_left = left
	motion = Motion.NONE
	mover.hide_actor()
	_head_steps = HEAD_REST_STEPS
	_stand(BODY_FIRST_EVENT, HEAD_REST_EVENT)

func hide_figure() -> void:
	for actor in [body, head, mover]:
		actor.hide_actor()

func move_by(offset: int) -> void:
	position.x += offset
	_started_x += offset
	for actor in [body, head, mover]:
		actor.move_to(actor.base_position + Vector2i(offset, 0))

func bounds() -> Rect2i:
	if motion != Motion.NONE:
		return _bounds(mover)
	return Rect2i(position, Vector2i(WIDTH, HEIGHT)).merge(_bounds(body))

func show_mouth(event_index: int) -> void:
	head.show_event(event_index)

func _base() -> Vector2i:
	return position + Vector2i(WIDTH if facing_left else 0, 0)

func _start(next_motion: Motion) -> void:
	motion = next_motion
	_started_x = position.x
	body.hide_actor()
	head.hide_actor()
	mover.load_sheet(_screen.stage.pack.sheet(SHEETS[motion]))
	mover.mirrored = facing_left
	mover.set_base_position(_base())
	var index = 1
	while not mover.current_track()[index].is_cel():
		index += 1
	mover.show_event(index)
	_is_fresh = true

func _step_motion() -> void:
	var index = mover.event_index + 1
	while true:
		var event: TlcAnimationEvent = mover.current_track()[index]
		if event.is_cel():
			mover.show_event(index)
			return
		match event.code:
			EVENT_HOLD:
				finish()
				return
			EVENT_CALLBACK:
				mover.event_index = index
				if event.offset_x == CALLBACK_END:
					return
				index += 1
			EVENT_HELD_BRANCH:
				mover.show_event(event.offset_x if crouch_held else event.offset_y)
				return
			EVENT_CONTINUE:
				_continue_at(event.offset_x)
				return
			_:
				finish()
				return

func _continue_at(event_index: int) -> void:
	var before = _bounds(mover).position
	mover.show_event(event_index)
	var shift = Vector2i(before.x - _bounds(mover).position.x, 0)
	mover.move_to(mover.base_position + shift)
	if mover.current_track()[event_index + 1].is_cel():
		mover.show_event(event_index + 1)

func _step_standing() -> void:
	var next_body = body.event_index + 1
	if next_body > BODY_LAST_EVENT:
		next_body = BODY_FIRST_EVENT
	body.show_event(next_body)
	if talking:
		return
	_head_steps -= 1
	if _head_steps > 0:
		return
	var next_head = head.event_index + 1
	if next_head > HEAD_BLINK_EVENT:
		next_head = HEAD_REST_EVENT
		_head_steps = HEAD_REST_STEPS
	else:
		_head_steps = 1
	head.show_event(next_head)

func _stand(body_event: int, head_event: int) -> void:
	for actor in [body, head]:
		actor.mirrored = facing_left
		actor.set_base_position(_base())
	body.show_event(body_event)
	head.show_event(head_event)

func _bounds(actor: TlcActor) -> Rect2i:
	var total = Rect2i()
	for cel in actor.drawn_cels:
		var shown = Rect2i(cel.position, actor.sheet.cel_size(cel.cel))
		total = shown if total.size == Vector2i.ZERO else total.merge(shown)
	return total
