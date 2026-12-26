class_name RrsWorldVisitor
extends RefCounted

enum State { ABSENT, ARRIVING, WAITING, LEAVING }

const STILL_EVENT = 1
const BLINK_EVENT = 2
const STILL_STEPS = 20
const MOUTH_OFFSET = 1
const REST_EVENT = STILL_EVENT

var state = State.ABSENT
var talking = false
var returns_after_leaving = false
var arrival: TlcActor = null
var departure: TlcActor = null
var waiting: TlcActor = null
var _screen: RrsScreen = null
var _blink_steps = STILL_STEPS

static func create(screen: RrsScreen, view: RrsComposition) -> RrsWorldVisitor:
	var visitor = RrsWorldVisitor.new()
	visitor._screen = screen
	visitor.arrival = view.actor(RrsAssets.WORLD_VISITOR_ARRIVE_NUMBER)
	visitor.departure = view.actor(RrsAssets.WORLD_VISITOR_LEAVE_NUMBER)
	visitor.waiting = view.actor(RrsAssets.WORLD_VISITOR_TALK_NUMBER)
	if visitor.arrival == null:
		return null
	visitor.departure.hide_actor()
	visitor.waiting.hide_actor()
	visitor.arrival.play(TlcShellScreen.FIRST_TRACK)
	return visitor

func arrive() -> void:
	if state == State.LEAVING:
		returns_after_leaving = true
	if state != State.ABSENT:
		return
	state = State.ARRIVING
	arrival.resume()
	_screen.play_sound(RrsAssets.VISITOR_ARRIVE_SOUND)

func stand_waiting() -> void:
	state = State.WAITING
	_blink_steps = STILL_STEPS
	arrival.hide_actor()
	waiting.show_event(STILL_EVENT)

func leave() -> void:
	if state != State.WAITING:
		return
	state = State.LEAVING
	waiting.hide_actor()
	departure.play(TlcShellScreen.FIRST_TRACK)
	departure.resume()
	_screen.play_sound(RrsAssets.VISITOR_LEAVE_SOUND)

func is_moving() -> bool:
	return state == State.ARRIVING or state == State.LEAVING

func update() -> void:
	if state == State.ARRIVING and arrival.state == TlcActor.ActorState.HELD:
		arrival.hide_actor()
		state = State.WAITING
		_blink_steps = STILL_STEPS
		waiting.show_event(STILL_EVENT)
	elif state == State.LEAVING and departure.state == TlcActor.ActorState.HELD:
		departure.hide_actor()
		arrival.play(TlcShellScreen.FIRST_TRACK)
		state = State.ABSENT
		if returns_after_leaving:
			returns_after_leaving = false
			arrive()

func step() -> void:
	if state != State.WAITING or talking:
		return
	_blink_steps -= 1
	if _blink_steps > 0:
		return
	if waiting.event_index == BLINK_EVENT:
		waiting.show_event(STILL_EVENT)
		_blink_steps = STILL_STEPS
	else:
		waiting.show_event(BLINK_EVENT)
		_blink_steps = 1
