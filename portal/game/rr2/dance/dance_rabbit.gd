class_name Rr2DanceRabbit
extends RefCounted

enum Mode { IDLE, STILL, NAMING, PRAISING, DANCING, SPEAKING, TALKING }

var screen: Rr2DanceScreen = null
var mode = Mode.IDLE
var idler: TlcActor = null
var namer: TlcActor = null
var praiser: TlcActor = null
var dancer: TlcActor = null
var opener: TlcActor = null
var follower: TlcActor = null
var closer: TlcActor = null
var helper: TlcActor = null
var talker: TlcActor = null
var _name_key = ""
var _lines: Array = []
var _speaker: TlcActor = null
var _talks_on = false

static func create(owner_screen: Rr2DanceScreen) -> Rr2DanceRabbit:
	var rabbit = Rr2DanceRabbit.new()
	rabbit.screen = owner_screen
	rabbit.idler = rabbit._add_actor(Rr2Assets.DANCE_RABBIT_IDLE)
	rabbit.namer = rabbit._add_actor(Rr2Assets.DANCE_RABBIT_NAME)
	rabbit.praiser = rabbit._add_actor(Rr2Assets.DANCE_RABBIT_PRAISE)
	rabbit.dancer = rabbit._add_actor(Rr2Assets.DANCE_RABBIT_DANCE)
	rabbit.opener = rabbit._add_actor(Rr2Assets.DANCE_RABBIT_AFTER_DEMO)
	rabbit.follower = rabbit._add_actor(Rr2Assets.DANCE_RABBIT_AFTER_DEMO_SECOND)
	rabbit.closer = rabbit._add_actor(Rr2Assets.DANCE_RABBIT_HELP_SECOND)
	rabbit.helper = rabbit._add_actor(Rr2Assets.DANCE_RABBIT_PANEL_HELP)
	rabbit.talker = rabbit._add_actor(Rr2Assets.DANCE_RABBIT_TALK)
	return rabbit

func rest() -> void:
	mode = Mode.IDLE
	_show(idler, Rr2Assets.SheetTrack.FIRST)

func hold_still() -> void:
	mode = Mode.STILL
	_show(idler, Rr2Assets.DANCE_RABBIT_STILL_TRACK)

func hide() -> void:
	mode = Mode.STILL
	for actor in _actors():
		actor.hide_actor()

func speak_after_demo() -> void:
	var speech = Rr2Assets.DANCE_AFTER_DEMO_SPEECH
	_speak([[opener, speech[0]], [follower, speech[1]]], false)

func speak_help() -> void:
	var speech = Rr2Assets.DANCE_RABBIT_HELP_SPEECH
	_speak([[follower, speech[0]], [closer, speech[1]]], true)

func speak_panel_help(level: int) -> void:
	_speak([[helper, Rr2Assets.DANCE_PANEL_HELP_SPEECH[level]]], false)

func is_speaking() -> bool:
	return mode == Mode.SPEAKING

func talk(speech_key: String) -> void:
	mode = Mode.TALKING
	_show(talker, Rr2Assets.SheetTrack.FIRST)
	screen.play_speech(speech_key)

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
	elif mode == Mode.SPEAKING:
		_continue_speaking()
	elif mode == Mode.TALKING:
		if screen.sound_channel().is_playing() and talker.state == TlcActor.ActorState.HELD:
			talker.play(Rr2Assets.SheetTrack.FIRST)
	elif mode == Mode.IDLE and idler.state == TlcActor.ActorState.HELD:
		var roll = screen.stage.random.randi() % Rr2Assets.DANCE_RABBIT_IDLE_ROLL
		idler.play(roll if roll <= Rr2Assets.DANCE_RABBIT_LAST_IDLE_TRACK else Rr2Assets.SheetTrack.FIRST)

func _speak(lines: Array, talks_on: bool) -> void:
	mode = Mode.SPEAKING
	_lines = lines
	_talks_on = talks_on
	_next_line()

func _next_line() -> void:
	var line: Array = _lines.pop_front()
	_speaker = line[0]
	_show(_speaker, Rr2Assets.SheetTrack.FIRST)
	screen.play_speech(line[1])

func _continue_speaking() -> void:
	if _speaker.state != TlcActor.ActorState.HELD:
		return
	if screen.sound_channel().is_playing():
		if _talks_on:
			_speaker = talker
			_show(talker, Rr2Assets.SheetTrack.FIRST)
	elif _lines.is_empty():
		rest()
	else:
		_next_line()

func _actors() -> Array:
	return [idler, namer, praiser, dancer, opener, follower, closer, helper, talker]

func _show(shown: TlcActor, track: int) -> void:
	for actor in _actors():
		if actor != shown:
			actor.hide_actor()
	shown.play(track)

func _add_actor(sheet_key: String) -> TlcActor:
	return screen.create_placed_actor(sheet_key, Rr2Assets.DANCE_RABBIT_LAYER, Rr2Assets.DANCE_RABBIT_POSITION)
