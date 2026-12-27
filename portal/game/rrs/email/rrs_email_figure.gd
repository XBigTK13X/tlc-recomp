class_name RrsEmailFigure
extends RefCounted

signal replaced(actor: TlcActor)

const CUE_ARRIVE = "arrive"
const CUE_TALK = "talk"
const CUE_LEAVE = "leave"
const START_EVENT = 1
const OFFER_CODE = 100

var talk_actor: TlcActor = null
var current: TlcActor = null
var _screen: RrsScreen = null
var _arrival: TlcActor = null
var _departure: TlcActor = null
var _gestures: Dictionary = {}

static func create(screen: RrsScreen, board: RrsEmailBoard) -> RrsEmailFigure:
	var figure = RrsEmailFigure.new()
	figure._screen = screen
	figure._arrival = board.composition.actor(RrsAssets.EMAIL_HELPER_ARRIVES)
	figure._departure = board.composition.actor(RrsAssets.EMAIL_HELPER_LEAVES)
	figure._departure.held.connect(figure._on_departed)
	figure.talk_actor = board.composition.actor(RrsAssets.EMAIL_HELPER_TALKS)
	for cue: String in RrsAssets.EMAIL_HELPER_GESTURES:
		var actor = board.composition.actor(RrsAssets.EMAIL_HELPER_GESTURES[cue])
		actor.screen_callback.connect(figure._on_sheet_callback)
		figure._gestures[cue] = actor
	return figure

func take_cue(cue: String) -> void:
	if cue == CUE_TALK:
		_show(talk_actor)
		return
	var actor = _actor_for(cue)
	if actor == null:
		return
	if RrsAssets.EMAIL_CUE_SOUNDS.has(cue):
		_screen.play_sound(RrsAssets.EMAIL_CUE_SOUNDS[cue])
	_play(actor)

func is_present() -> bool:
	return current != null

func is_busy() -> bool:
	return current != null and current.state == TlcActor.ActorState.PLAYING

func dismiss() -> void:
	if current != null and current != _departure:
		_play(_departure)

func _actor_for(cue: String) -> TlcActor:
	if cue == CUE_ARRIVE:
		return _arrival
	if cue == CUE_LEAVE:
		return _departure
	return _gestures.get(cue)

func _show(actor: TlcActor) -> void:
	if current != null and current != actor:
		current.hide_actor()
		replaced.emit(current)
	current = actor
	actor.show_event(START_EVENT)

func _play(actor: TlcActor) -> void:
	_show(actor)
	actor.resume()

func _on_departed() -> void:
	if current == _departure:
		_departure.hide_actor()
		current = null

func _on_sheet_callback(_code: int, event: TlcAnimationEvent) -> void:
	if event.offset_x == OFFER_CODE:
		_screen.play_sound(RrsAssets.EMAIL_OFFER_SOUND)
