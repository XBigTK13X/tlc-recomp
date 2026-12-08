class_name Rr2MatchRabbit
extends RefCounted

enum Help { NONE, RABBIT, PANEL }

var screen: Rr2MatchScreen = null
var idler: TlcActor = null
var talker: TlcActor = null
var help = Help.NONE
var _speech_key = ""
var _talk_track = 0
var _script: Array = []

static func create(owner_screen: Rr2MatchScreen) -> Rr2MatchRabbit:
	var rabbit = Rr2MatchRabbit.new()
	rabbit.screen = owner_screen
	rabbit.idler = owner_screen.create_placed_actor(Rr2Assets.MATCH_RABBIT_IDLE, Rr2Assets.MATCH_RABBIT_LAYER, Rr2Assets.MATCH_RABBIT_POSITION)
	rabbit.talker = owner_screen.create_placed_actor(Rr2Assets.MATCH_RABBIT_TALK, Rr2Assets.MATCH_RABBIT_LAYER, Rr2Assets.MATCH_RABBIT_TALK_POSITION)
	return rabbit

func rest() -> void:
	_idle(Rr2Assets.SheetTrack.FIRST)

func face_panel() -> void:
	_idle(Rr2Assets.MATCH_RABBIT_PANEL_TRACK)

func hide() -> void:
	_stop_talking()
	idler.hide_actor()
	talker.hide_actor()

func talk(track: int, speech_key: String) -> void:
	if is_helping():
		return
	_speech_key = speech_key
	_talk_track = track
	idler.hide_actor()
	talker.play(track)

func start_help(kind: Help) -> void:
	var scripts: Array = Rr2Assets.MATCH_RABBIT_HELP_SCRIPTS if kind == Help.RABBIT else Rr2Assets.MATCH_PANEL_HELP_SCRIPTS
	_speech_key = ""
	help = kind
	_script = scripts[screen.rules.level].duplicate()
	_talk_track = Rr2Assets.MATCH_RABBIT_SCRIPT_TRACK
	idler.hide_actor()
	talker.play(_talk_track)
	_say_next()

func is_helping() -> bool:
	return help != Help.NONE

func is_talking() -> bool:
	return _speech_key != ""

func tick() -> void:
	if is_helping():
		_tick_help()
	elif is_talking():
		var channel: TlcSoundChannel = screen.sound_channel()
		if not channel.is_playing_key(_speech_key):
			rest()
		else:
			_keep_talking()
	elif idler.state == TlcActor.ActorState.HELD:
		var roll = screen.stage.random.randi() % Rr2Assets.MATCH_RABBIT_IDLE_ROLL
		idler.play(roll if roll <= Rr2Assets.MATCH_RABBIT_LAST_IDLE_TRACK else Rr2Assets.SheetTrack.FIRST)

func _tick_help() -> void:
	if screen.sound_channel().is_playing():
		_keep_talking()
	elif _script.is_empty():
		rest()
	else:
		_say_next()

func _keep_talking() -> void:
	if talker.state == TlcActor.ActorState.HELD:
		talker.play(_talk_track)

func _say_next() -> void:
	var sound_id: int = _script.pop_front()
	if sound_id < 0:
		var card_index = screen.rules.hint_card()
		if card_index >= 0 and sound_id == Rr2Assets.MATCH_SCRIPT_PARTNER:
			card_index = screen.rules.partner_card(card_index)
		if card_index < 0:
			return
		sound_id = screen.rules.cards[card_index].sound_id
	screen.play_speech(Rr2Assets.match_speech(sound_id))

func _stop_talking() -> void:
	help = Help.NONE
	_script = []
	_speech_key = ""

func _idle(track: int) -> void:
	_stop_talking()
	talker.hide_actor()
	idler.play(track)
