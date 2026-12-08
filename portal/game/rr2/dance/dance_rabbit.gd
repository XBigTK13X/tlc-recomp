class_name Rr2DanceRabbit
extends RefCounted

enum Mode { IDLE, NAMING, PRAISING, DANCING }

var screen: Rr2DanceScreen = null
var mode = Mode.IDLE
var idler: TlcActor = null
var namer: TlcActor = null
var praiser: TlcActor = null
var dancer: TlcActor = null
var _name_key = ""

static func create(owner_screen: Rr2DanceScreen) -> Rr2DanceRabbit:
	var rabbit = Rr2DanceRabbit.new()
	rabbit.screen = owner_screen
	rabbit.idler = rabbit._add_actor(Rr2Assets.DANCE_RABBIT_IDLE)
	rabbit.namer = rabbit._add_actor(Rr2Assets.DANCE_RABBIT_NAME)
	rabbit.praiser = rabbit._add_actor(Rr2Assets.DANCE_RABBIT_PRAISE)
	rabbit.dancer = rabbit._add_actor(Rr2Assets.DANCE_RABBIT_DANCE)
	return rabbit

func rest() -> void:
	mode = Mode.IDLE
	_show(idler, Rr2Assets.SheetTrack.FIRST)

func face_panel() -> void:
	mode = Mode.IDLE
	_show(idler, Rr2Assets.DANCE_RABBIT_STILL_TRACK)

func say_name(name_key: String) -> void:
	mode = Mode.NAMING
	_name_key = name_key
	_show(namer, Rr2Assets.SheetTrack.FIRST)

func praise() -> void:
	mode = Mode.PRAISING
	_show(praiser, Rr2Assets.SheetTrack.FIRST)

func dance() -> void:
	mode = Mode.DANCING
	_show(dancer, Rr2Assets.SheetTrack.FIRST)

func is_praise_held() -> bool:
	return praiser.state == TlcActor.ActorState.HELD

func tick() -> void:
	if mode == Mode.NAMING:
		if not screen.sound_channel().is_playing_key(_name_key):
			rest()
	elif mode == Mode.DANCING:
		if dancer.state == TlcActor.ActorState.HELD:
			dancer.play(Rr2Assets.SheetTrack.FIRST)
	elif mode == Mode.IDLE and idler.state == TlcActor.ActorState.HELD:
		var roll = screen.stage.random.randi() % Rr2Assets.DANCE_RABBIT_IDLE_ROLL
		idler.play(roll if roll <= Rr2Assets.DANCE_RABBIT_LAST_IDLE_TRACK else Rr2Assets.SheetTrack.FIRST)

func _show(shown: TlcActor, track: int) -> void:
	for actor in [idler, namer, praiser, dancer]:
		if actor != shown:
			actor.hide_actor()
	shown.play(track)

func _add_actor(sheet_key: String) -> TlcActor:
	return screen.create_placed_actor(sheet_key, Rr2Assets.DANCE_RABBIT_LAYER, Rr2Assets.DANCE_RABBIT_POSITION)
