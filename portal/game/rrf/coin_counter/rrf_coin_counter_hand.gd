class_name RrfCoinCounterHand
extends RefCounted

const FIRST_TRACK = 0
const REST_FRAME = 0
const NO_POINT = Vector2i(-1, -1)
const FIELD_COIN_PLACES = "coin_places"

var hand_actor: TlcActor = null
var carried_actor: TlcActor = null
var coin_actors: Array[Array] = []
var offsets: Array[Array] = []
var top = RrfAssets.COIN_COUNTER_HAND_DOWN_Y
var is_shown = false
var _picked_at = NO_POINT
var _screen: RrfScreen = null
var _rules: RrfCoinCounterRules = null
var _places: Array[Vector2i] = []
var _coins: TlcAnimationSheet = null
var _carried: TlcAnimationSheet = null

static func create(screen: RrfScreen, rules: RrfCoinCounterRules, table: Dictionary) -> RrfCoinCounterHand:
	var hand = RrfCoinCounterHand.new()
	hand._screen = screen
	hand._rules = rules
	for place in table[FIELD_COIN_PLACES]:
		hand._places.append(Vector2i(int(place[0]), int(place[1])))
	hand._coins = screen.stage.pack.sheet(RrfAssets.COIN_COUNTER_COIN_SHEET)
	hand._carried = screen.stage.pack.sheet(RrfAssets.COIN_COUNTER_CARRIED_SHEET)
	hand.hand_actor = screen.create_actor(RrfAssets.COIN_COUNTER_HAND_SHEET, RrfAssets.COIN_COUNTER_HAND_LAYER)
	hand.carried_actor = screen.create_actor(RrfAssets.COIN_COUNTER_CARRIED_SHEET, RrfAssets.COIN_COUNTER_CARRIED_LAYER)
	return hand

func rise() -> RrfQueueAction:
	return RrfQueueAction.counted(_step_count(), _lay_out, _step_up)

func lower() -> RrfQueueAction:
	return RrfQueueAction.counted(_step_count(), func(): pass, _step_down)

func coin_position(kind: int, index: int) -> Vector2i:
	return _places[kind] + Vector2i(offsets[kind][index], top - RrfAssets.COIN_COUNTER_HAND_UP_Y - RrfAssets.COIN_COUNTER_COIN_PITCH * index)

func kind_at(point: Vector2i) -> int:
	if not is_shown or _rules.carried() != RrfCoinCounterRules.NOTHING:
		return RrfCoinCounterRules.NOTHING
	for kind in coin_actors.size():
		var count = _rules.coins(kind)
		if count == 0:
			continue
		var size = _size_of(_coins, kind) + Vector2i(0, RrfAssets.COIN_COUNTER_COIN_PITCH * count)
		if Rect2i(coin_position(kind, count - 1), size).has_point(point):
			return kind
	return RrfCoinCounterRules.NOTHING

func take_at(point: Vector2i) -> bool:
	var kind = kind_at(point)
	if kind == RrfCoinCounterRules.NOTHING or not _rules.take(kind):
		return false
	_refresh_stacks()
	_place(carried_actor, _carried, kind, point - _size_of(_carried, kind) / 2)
	return true

func remember_touch(point: Vector2i) -> void:
	_picked_at = point

func forget_touch() -> void:
	_picked_at = NO_POINT

func is_dragged_to(point: Vector2i) -> bool:
	var picked_at = _picked_at
	forget_touch()
	return picked_at != NO_POINT and _rules.carried() != RrfCoinCounterRules.NOTHING and Vector2(point - picked_at).length() > RrfAssets.COIN_COUNTER_TOUCH_DRAG_DISTANCE

func put_back() -> bool:
	if not _rules.put_back():
		return false
	drop_carried()
	_refresh_stacks()
	return true

func drop_carried() -> void:
	carried_actor.hide_actor()

func carry_to(point: Vector2i) -> void:
	var kind = _rules.carried()
	if kind != RrfCoinCounterRules.NOTHING:
		_place(carried_actor, _carried, kind, point - _size_of(_carried, kind) / 2)

func _step_count() -> int:
	return (RrfAssets.COIN_COUNTER_HAND_DOWN_Y - RrfAssets.COIN_COUNTER_HAND_UP_Y) / RrfAssets.COIN_COUNTER_HAND_STEP

func _lay_out() -> void:
	_release_coins()
	top = RrfAssets.COIN_COUNTER_HAND_DOWN_Y
	is_shown = true
	offsets = _rules.lay_out()
	for kind in offsets.size():
		var actors: Array[TlcActor] = []
		for index in offsets[kind].size():
			var actor = _screen.create_actor(RrfAssets.COIN_COUNTER_COIN_SHEET, RrfAssets.COIN_COUNTER_COIN_LAYER + index)
			_place(actor, _coins, kind, coin_position(kind, index))
			actors.append(actor)
		coin_actors.append(actors)
	_place(hand_actor, hand_actor.sheet, REST_FRAME, Vector2i(0, top))

func _step_up(_step: int) -> void:
	_move(-RrfAssets.COIN_COUNTER_HAND_STEP)

func _step_down(step: int) -> void:
	_move(RrfAssets.COIN_COUNTER_HAND_STEP)
	if step == _step_count() - 1:
		is_shown = false
		hand_actor.hide_actor()
		_release_coins()

func _move(distance: int) -> void:
	top += distance
	hand_actor.move_to(hand_actor.base_position + Vector2i(0, distance))
	for actors in coin_actors:
		for actor in actors:
			actor.move_to(actor.base_position + Vector2i(0, distance))

func _refresh_stacks() -> void:
	for kind in coin_actors.size():
		for index in coin_actors[kind].size():
			coin_actors[kind][index].visible = index < _rules.coins(kind)

func _release_coins() -> void:
	for actors in coin_actors:
		for actor in actors:
			_screen.release_actor(actor)
	coin_actors.clear()

func _size_of(sheet: TlcAnimationSheet, frame: int) -> Vector2i:
	return sheet.cel_size(sheet.frame_front_cel(FIRST_TRACK, frame).code)

func _place(actor: TlcActor, sheet: TlcAnimationSheet, frame: int, position: Vector2i) -> void:
	var event = sheet.frame_front_cel(FIRST_TRACK, frame)
	actor.base_position = position - Vector2i(event.offset_x, event.offset_y)
	actor.show_frame(FIRST_TRACK, frame)
