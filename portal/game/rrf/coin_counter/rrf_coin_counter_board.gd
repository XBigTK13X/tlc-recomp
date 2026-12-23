class_name RrfCoinCounterBoard
extends RefCounted

const FIRST_TRACK = 0
const HIDDEN = -1
const REST_FRAME = 0
const GREEN_FRAME = 0
const PRESSED_FRAME = 1
const RED_FRAME = 2
const PRESS_TICKS = 1
const MOVING_HAT_SHEET = "2160"

var things: Array[TlcActor] = []
var arrows: Array[TlcActor] = []
var arrow_frames: Array[int] = []
var worn: Array[TlcActor] = []
var lit_actor: TlcActor = null
var cup: TlcActor = null
var rim: TlcActor = null
var door: TlcActor = null
var lit_stand = RrfCoinCounterRules.NOTHING
var cup_frame = REST_FRAME
var _screen: RrfScreen = null
var _rules: RrfCoinCounterRules = null
var _arrow_ticks: Array[int] = []
var _cup_ticks = 0

static func create(screen: RrfScreen, rules: RrfCoinCounterRules) -> RrfCoinCounterBoard:
	var board = RrfCoinCounterBoard.new()
	board._screen = screen
	board._rules = rules
	board._build()
	return board

func stand_count() -> int:
	return things.size()

func show_all() -> void:
	for stand in stand_count():
		show_thing(stand)
		worn[stand].hide_actor()
	show_arrows()
	light(RrfCoinCounterRules.NOTHING)

func show_thing(stand: int) -> void:
	if _rules.is_sold(stand):
		things[stand].hide_actor()
	else:
		things[stand].show_frame(FIRST_TRACK, _rules.thing(stand))

func sell(stand: int) -> void:
	show_thing(stand)
	_wear(stand)
	show_arrows()

func show_arrows() -> void:
	for stand in stand_count():
		_show_arrow(stand, _resting_arrow(stand))

func show_all_arrows(frame: int) -> void:
	for stand in stand_count():
		_show_arrow(stand, frame)

func press_arrow(stand: int) -> void:
	_arrow_ticks[stand] = PRESS_TICKS
	_show_arrow(stand, PRESSED_FRAME)

func press_cup() -> void:
	_cup_ticks = PRESS_TICKS
	_show_cup(PRESSED_FRAME)

func light(stand: int) -> void:
	lit_stand = stand
	if stand == RrfCoinCounterRules.NOTHING:
		lit_actor.hide_actor()
		return
	lit_actor.base_position = Vector2i(0, RrfAssets.COIN_COUNTER_STAND_PITCH * stand)
	lit_actor.play(FIRST_TRACK)
	lit_actor.step()

func tick() -> void:
	for stand in stand_count():
		if _arrow_ticks[stand] == 0:
			continue
		_arrow_ticks[stand] -= 1
		if _arrow_ticks[stand] == 0:
			_show_arrow(stand, _resting_arrow(stand))
	if _cup_ticks > 0:
		_cup_ticks -= 1
		if _cup_ticks == 0:
			_show_cup(REST_FRAME)

func _resting_arrow(stand: int) -> int:
	var is_free = not _rules.is_sold(stand) and _rules.chosen() == RrfCoinCounterRules.NOTHING
	return GREEN_FRAME if is_free else RED_FRAME

func _show_arrow(stand: int, frame: int) -> void:
	arrow_frames[stand] = frame
	arrows[stand].show_frame(FIRST_TRACK, frame)

func _show_cup(frame: int) -> void:
	cup_frame = frame
	cup.show_frame(FIRST_TRACK, frame)

func _wear(stand: int) -> void:
	var key = str(RrfAssets.COIN_COUNTER_WORN_BASES[stand] + _rules.thing(stand))
	var actor = worn[stand]
	actor.load_sheet(_screen.stage.pack.sheet(key))
	if key == MOVING_HAT_SHEET:
		actor.play(FIRST_TRACK)
		actor.step()
	else:
		actor.show_frame(FIRST_TRACK, REST_FRAME)
	for other_stand in RrfAssets.COIN_COUNTER_WORN_ORDER:
		worn[other_stand].layer = worn[other_stand].layer

func _build() -> void:
	door = _still(RrfAssets.COIN_COUNTER_DOOR_SHEET, RrfAssets.COIN_COUNTER_DOOR_LAYER)
	for stand in RrfAssets.COIN_COUNTER_THING_SHEETS.size():
		things.append(_screen.create_actor(RrfAssets.COIN_COUNTER_THING_SHEETS[stand], RrfAssets.COIN_COUNTER_THING_LAYER))
	lit_actor = _screen.create_actor(RrfAssets.COIN_COUNTER_LIT_SHEET, RrfAssets.COIN_COUNTER_LIT_LAYER)
	cup = _still(RrfAssets.COIN_COUNTER_CUP_SHEET, RrfAssets.COIN_COUNTER_LIT_LAYER)
	worn.resize(things.size())
	for stand in RrfAssets.COIN_COUNTER_WORN_ORDER:
		worn[stand] = _screen.create_actor(str(RrfAssets.COIN_COUNTER_WORN_BASES[stand]), RrfAssets.COIN_COUNTER_WORN_LAYER)
	for stand in things.size():
		var arrow = _screen.create_actor(RrfAssets.COIN_COUNTER_ARROW_SHEET, RrfAssets.COIN_COUNTER_WORN_LAYER)
		arrow.base_position = Vector2i(0, RrfAssets.COIN_COUNTER_STAND_PITCH * stand)
		arrows.append(arrow)
	arrow_frames.resize(things.size())
	_arrow_ticks.resize(things.size())
	rim = _still(RrfAssets.COIN_COUNTER_RIM_SHEET, RrfAssets.COIN_COUNTER_HAND_LAYER)

func _still(sheet_key: String, layer: int) -> TlcActor:
	var actor = _screen.create_actor(sheet_key, layer)
	actor.show_frame(FIRST_TRACK, REST_FRAME)
	return actor
