class_name RrsRunwayCourse
extends RefCounted

enum Outcome { SENT, HIT, FITTED, LIFE_LOST, FELL, OUT_OF_LIVES, FINISHED }

const SLOT_COUNT = 4
const OPENING_STEPS = 12
const HIT_EVENT = 20
const LAST_OBJECT_EVENT = 32
const LAST_BURST_EVENT = 3
const SHAPE_POINTS = 10
const LIFE_COUNT = 3
const NO_SLOT = -1

var slots: Array[RrsRunwayObject] = []
var earned: int = 0
var lives: int = LIFE_COUNT
var is_over: bool = false
var _deck: RrsRunwayDeck
var _gap: int
var _steps: int = 0
var _may_send: bool = false

func _init(deck: RrsRunwayDeck, gap: int) -> void:
	_deck = deck
	_gap = gap
	slots.resize(SLOT_COUNT)

func possible() -> int:
	return _deck.fitting_sent * SHAPE_POINTS

func step(runner: RrsRunwayRunner) -> Array[Dictionary]:
	var outcomes: Array[Dictionary] = []
	if is_over:
		return outcomes
	_steps += 1
	if _steps <= OPENING_STEPS:
		return outcomes
	if _deck.is_spent() and slots.count(null) == SLOT_COUNT:
		is_over = true
		_report(outcomes, Outcome.FINISHED, NO_SLOT)
		return outcomes
	var may_send = _may_send
	for slot in SLOT_COUNT:
		if slots[slot] != null:
			_advance(slot, runner, outcomes)
		elif may_send:
			slots[slot] = _deck.draw()
			if slots[slot] != null:
				may_send = false
				_report(outcomes, Outcome.SENT, slot)
	_may_send = slots.all(_has_made_room)
	return outcomes

func _has_made_room(object: RrsRunwayObject) -> bool:
	return object == null or object.burst_event > 0 or object.event >= _gap

func _advance(slot: int, runner: RrsRunwayRunner, outcomes: Array[Dictionary]) -> void:
	var object = slots[slot]
	if object.burst_event > 0:
		object.burst_event += 1
		if object.burst_event > LAST_BURST_EVENT:
			slots[slot] = null
			_settle(object, slot, runner, outcomes)
		return
	object.event += 1
	if object.event > LAST_OBJECT_EVENT:
		slots[slot] = null
	elif object.event == HIT_EVENT and object.lane == runner.lane and not runner.is_airborne:
		if object.kind == RrsRunwayObject.Kind.FALL:
			is_over = true
			_report(outcomes, Outcome.FELL, slot)
		else:
			object.burst_event = 1
			_report(outcomes, Outcome.HIT, slot)

func _settle(object: RrsRunwayObject, slot: int, runner: RrsRunwayRunner, outcomes: Array[Dictionary]) -> void:
	if object.kind == RrsRunwayObject.Kind.FITTING:
		earned += SHAPE_POINTS
		_report(outcomes, Outcome.FITTED, slot)
		return
	lives -= 1
	runner.stumble()
	_report(outcomes, Outcome.LIFE_LOST, slot)
	if lives == 0:
		is_over = true
		_report(outcomes, Outcome.OUT_OF_LIVES, slot)

func _report(outcomes: Array[Dictionary], outcome: Outcome, slot: int) -> void:
	outcomes.append({"outcome": outcome, "slot": slot})
