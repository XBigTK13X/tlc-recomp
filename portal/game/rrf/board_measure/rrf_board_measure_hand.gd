class_name RrfBoardMeasureHand
extends RefCounted

const FIRST_TRACK = 0
const GRIP_X = 35
const NO_POINT = Vector2i(-1, -1)

var block_actors: Array[TlcActor] = []
var _picked_at = NO_POINT
var _screen: RrfScreen = null
var _rules: RrfBoardMeasureRules = null
var _rack: RrfBoardMeasureRack = null

static func create(screen: RrfScreen, rules: RrfBoardMeasureRules, rack: RrfBoardMeasureRack) -> RrfBoardMeasureHand:
	var hand = RrfBoardMeasureHand.new()
	hand._screen = screen
	hand._rules = rules
	hand._rack = rack
	for key in RrfAssets.BOARD_MEASURE_BLOCK_SHEETS:
		hand.block_actors.append(screen.create_actor(key, RrfAssets.BOARD_MEASURE_CARRIED_LAYER))
	return hand

func is_holding() -> bool:
	return _rules.has_block() or _rules.carried_board() != RrfBoardMeasureRules.NOTHING

func board_position(point: Vector2i) -> Vector2i:
	var length = _rules.boards()[_rules.carried_board()].length
	return point - Vector2i(GRIP_X, RrfAssets.BOARD_MEASURE_BOARD_SIZE.y - length / 2)

func set_shown(shown: bool) -> void:
	if _rules.has_block():
		block_actors[_rules.unit()].visible = shown
	elif _rules.carried_board() != RrfBoardMeasureRules.NOTHING:
		_rack.actors[_rules.carried_board()].visible = shown

func carry_to(point: Vector2i) -> void:
	if _rules.has_block():
		var actor = block_actors[_rules.unit()]
		var event = actor.sheet.frame_front_cel(FIRST_TRACK, 0)
		actor.base_position = point - actor.sheet.cel_size(event.code) / 2 - Vector2i(event.offset_x, event.offset_y)
		actor.show_frame(FIRST_TRACK, 0)
	elif _rules.carried_board() != RrfBoardMeasureRules.NOTHING:
		_rack.carry(_rules.carried_board(), board_position(point))

func take(point: Vector2i) -> void:
	carry_to(point)
	_screen.module.cursors.hide_cursor()

func release() -> void:
	drop_block()
	_screen.module.cursors.show_cursor()

func drop_block() -> void:
	for actor in block_actors:
		actor.hide_actor()

func remember_touch(point: Vector2i) -> void:
	_picked_at = point

func forget_touch() -> void:
	_picked_at = NO_POINT

func is_dragged_to(point: Vector2i) -> bool:
	var picked_at = _picked_at
	forget_touch()
	return picked_at != NO_POINT and is_holding() and Vector2(point - picked_at).length() > RrfAssets.BOARD_MEASURE_TOUCH_DRAG_DISTANCE
