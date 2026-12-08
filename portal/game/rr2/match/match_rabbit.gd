class_name Rr2MatchRabbit
extends RefCounted

var screen: Rr2Screen = null
var idler: TlcActor = null
var talker: TlcActor = null
var _speech_key = ""
var _talk_track = 0

static func create(owner_screen: Rr2Screen) -> Rr2MatchRabbit:
	var rabbit = Rr2MatchRabbit.new()
	rabbit.screen = owner_screen
	rabbit.idler = owner_screen.create_placed_actor(Rr2Assets.MATCH_RABBIT_IDLE, Rr2Assets.MATCH_RABBIT_LAYER, Rr2Assets.MATCH_RABBIT_POSITION)
	rabbit.talker = owner_screen.create_placed_actor(Rr2Assets.MATCH_RABBIT_TALK, Rr2Assets.MATCH_RABBIT_LAYER, Rr2Assets.MATCH_RABBIT_TALK_POSITION)
	return rabbit

func rest() -> void:
	_idle(Rr2Assets.SheetTrack.FIRST)

func face_panel() -> void:
	_idle(Rr2Assets.MATCH_RABBIT_PANEL_TRACK)

func talk(track: int, speech_key: String) -> void:
	_speech_key = speech_key
	_talk_track = track
	idler.hide_actor()
	talker.play(track)

func is_talking() -> bool:
	return _speech_key != ""

func tick() -> void:
	if is_talking():
		var channel: TlcSoundChannel = screen.sound_channel()
		if not channel.is_playing_key(_speech_key):
			rest()
		elif talker.state == TlcActor.ActorState.HELD:
			talker.play(_talk_track)
	elif idler.state == TlcActor.ActorState.HELD:
		var roll = screen.stage.random.randi() % Rr2Assets.MATCH_RABBIT_IDLE_ROLL
		idler.play(roll if roll <= Rr2Assets.MATCH_RABBIT_LAST_IDLE_TRACK else Rr2Assets.SheetTrack.FIRST)

func _idle(track: int) -> void:
	_speech_key = ""
	talker.hide_actor()
	idler.play(track)
