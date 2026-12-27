class_name RrsRoomReward
extends RefCounted

enum Phase { WAITING, HOLDER, BURST, LINE, FLIGHT, DONE }

const FLIGHT_LAYER = 9999

var phase = Phase.WAITING
var holder: TlcActor = null
var piece: TlcActor = null
var burst: TlcActor = null
var _screen: RrsRoomScreen = null
var _talker: RrsActivityRoomTalker = null
var _kind = ""
var _activity = 0
var _flight_step = 0
var _flight_start = Vector2i.ZERO
var _flight_way = Vector2i.ZERO

static func create(screen: RrsRoomScreen, talker: RrsActivityRoomTalker, kind: String, activity: int) -> RrsRoomReward:
	var reward = RrsRoomReward.new()
	reward._screen = screen
	reward._talker = talker
	reward._kind = kind
	reward._activity = activity
	reward.holder = screen.sheet_actor(RrsAssets.ACTIVITY_ROOM_HOLDER_SHEETS[kind])
	reward.piece = screen.sheet_actor(RrsAssets.ACTIVITY_ROOM_PIECE_SHEET)
	reward.burst = screen.sheet_actor(RrsAssets.ACTIVITY_ROOM_BURST_SHEETS[kind])
	for actor in [reward.holder, reward.piece, reward.burst]:
		if actor != null:
			actor.layer = RrsRoomScreen.FRONT_LAYER
	reward.holder.play(TlcShellScreen.FIRST_TRACK)
	talker.line_queue.ended.connect(reward.line_is_over)
	return reward

func stand_open() -> void:
	phase = Phase.DONE
	holder.show_event(RrsRoomRules.HOLDER_OPEN_EVENTS[_kind])

func start() -> void:
	phase = Phase.HOLDER
	holder.resume()
	_screen.play_sound(RrsRoomRules.HOLDER_SOUNDS[_kind])

func line_is_over() -> void:
	if phase != Phase.LINE:
		return
	phase = Phase.FLIGHT
	_flight_step = 0
	_flight_start = piece.base_position
	_flight_way = RrsAssets.BEZEL_BUTTON_POSITION - Vector2i(piece.drawn_cels.back().position)

func update() -> void:
	if phase == Phase.HOLDER and holder.state == TlcActor.ActorState.HELD:
		phase = Phase.BURST
		piece.show_event(_activity)
		burst.play(TlcShellScreen.FIRST_TRACK, 0, TlcActor.NO_END_FRAME, 1)
		_screen.play_sound(RrsAssets.ACTIVITY_ROOM_BURST_SOUND)
	elif phase == Phase.BURST and burst.state != TlcActor.ActorState.PLAYING:
		burst.hide_actor()
		phase = Phase.LINE
		_talker.say_reward()

func step() -> void:
	if phase != Phase.FLIGHT:
		return
	_flight_step += 1
	if _flight_step == 1:
		_screen.play_sound(RrsAssets.ACTIVITY_ROOM_PIECE_LEAVES_SOUND)
	if _flight_step == RrsRoomRules.FLIGHT_FRONT_STEP:
		piece.layer = FLIGHT_LAYER
	piece.move_to(_flight_start + RrsRoomRules.flight_offset(_flight_way, _flight_step))
	if _flight_step == RrsRoomRules.FLIGHT_STEPS:
		phase = Phase.DONE
		piece.hide_actor()
		_screen.play_sound(RrsAssets.ACTIVITY_ROOM_PIECE_ARRIVES_SOUND)
