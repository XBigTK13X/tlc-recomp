class_name RrsRunwayDeck
extends RefCounted

const CARD_COUNT = 40
const FITTING_CARD_COUNT = 25
const WRONG_CARD_COUNT = 10
const LANE_COUNT = 3
const NEEDED_FITTING = 5
const FALL_PICTURE = 9
const BARRIER_PICTURE = 10
const BARRIER_NUMBER = 1

var cards: Array = []
var sent: int = 0
var fitting_sent: int = 0
var _run_row: Dictionary
var _length: int
var _random: RandomNumberGenerator
var _last_lane: int = -1

func _init(run_row: Dictionary, length: int, random: RandomNumberGenerator) -> void:
	_run_row = run_row
	_length = length
	_random = random
	cards = range(CARD_COUNT)
	for ii in range(CARD_COUNT - 1, 0, -1):
		var other = _random.randi_range(0, ii)
		var card: int = cards[ii]
		cards[ii] = cards[other]
		cards[other] = card

func is_spent() -> bool:
	return sent >= _length and fitting_sent >= NEEDED_FITTING

func draw() -> RrsRunwayObject:
	if is_spent() or cards.is_empty():
		return null
	var card: int = cards.pop_front()
	if sent == 0:
		card = 0
	_last_lane = RrsRunwayRules.next_draw(LANE_COUNT, _last_lane, _random)
	sent += 1
	if card < FITTING_CARD_COUNT:
		fitting_sent += 1
		return _shape(RrsRunwayObject.Kind.FITTING, _run_row.fitting)
	if card < FITTING_CARD_COUNT + WRONG_CARD_COUNT or _obstacle_count() == 0:
		return _shape(RrsRunwayObject.Kind.WRONG, _run_row.wrong)
	return _obstacle()

func _shape(kind: RrsRunwayObject.Kind, shapes: Array) -> RrsRunwayObject:
	var picture = int(shapes[_random.randi_range(0, shapes.size() - 1)])
	return RrsRunwayObject.new(kind, picture, _last_lane)

func _obstacle_count() -> int:
	return int(_run_row.falls) + int(_run_row.barriers)

func _obstacle() -> RrsRunwayObject:
	var is_barrier = _random.randi_range(0, _obstacle_count() - 1) == BARRIER_NUMBER
	var lanes: Array = _run_row.obstacle_lanes
	var lane = int(lanes[_random.randi_range(0, lanes.size() - 1)])
	if is_barrier:
		return RrsRunwayObject.new(RrsRunwayObject.Kind.BARRIER, BARRIER_PICTURE, lane)
	return RrsRunwayObject.new(RrsRunwayObject.Kind.FALL, FALL_PICTURE, lane)
