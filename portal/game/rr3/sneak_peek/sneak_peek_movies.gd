class_name Rr3SneakPeekMovies
extends Rr3Screen

enum Kind { INTRO, DEADLINE }
enum Command { NONE, SKIP, SKIP_ALL }
enum Part { NONE, MOVIE, TITLE }

const EFFECT_PRIORITY = 4

var kind: Kind = Kind.INTRO
var old_level = 0
var part: Part = Part.NONE
var scene: Dictionary = {}
var actor: TlcActor = null
var loop_actor: TlcActor = null
var sheet_index = 0
var _command: Command = Command.NONE
var _voices: Array = []
var _voice = ""
var _voice_wait = 0
var _effect = ""

func enter() -> void:
	stop_sound()
	module.host.use_music_player().stop()
	start_script(_run)

func exit() -> void:
	stop_sound()
	module.host.use_music_player().stop()

func on_pointer(event: InputEventMouse) -> bool:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_command = Command.SKIP
	return true

func on_key(keycode: Key) -> void:
	match keycode:
		KEY_ENTER, KEY_KP_ENTER:
			_command = Command.SKIP
		KEY_SPACE:
			_command = Command.SKIP_ALL
		KEY_ESCAPE:
			sequence.cancel()
			stop_sound()
			module.host.use_music_player().stop()
			module.show_main_menu()

func on_tick() -> void:
	if loop_actor != null and _is_done(loop_actor):
		loop_actor.play(Rr3Assets.SheetTrack.FIRST)
	if _voice != "" and sound_channel().is_playing_key(_voice):
		return
	if _voices.is_empty():
		return
	if _voice_wait < _voices[0][0]:
		_voice_wait += 1
		return
	_voice = Rr3Assets.peek_line_voice(_voices.pop_front()[1])
	_voice_wait = 0
	start_line(_voice)

func _run() -> void:
	if kind == Kind.INTRO:
		if not await _run_intro():
			return
	elif not await _run_deadline():
		return
	_clear_scene()
	module.host.use_music_player().stop()
	module.show_peek_board()

func _run_intro() -> bool:
	var level = module.level(Rr3Session.activity_name(Rr3Assets.Activity.SNEAK_PEEK))
	module.host.use_music_player().play(Rr3Assets.SNEAK_PEEK_MUSIC, true)
	for intro_scene in Rr3Assets.SNEAK_PEEK_INTRO_MOVIES[level]:
		if not await _play(intro_scene):
			return false
		if _command == Command.SKIP_ALL:
			return true
	_clear_scene()
	module.host.use_music_player().stop()
	return await _show_title(level)

func _run_deadline() -> bool:
	module.host.use_music_player().play(Rr3Assets.SNEAK_PEEK_MUSIC, true)
	var variant = Rr3SneakPeekRules.deadline_variant(old_level)
	for deadline_scene in Rr3Assets.SNEAK_PEEK_DEADLINE_MOVIES[variant - 1]:
		if not await _play(deadline_scene):
			return false
		if _command == Command.SKIP_ALL:
			break
	return true

func _show_title(level: int) -> bool:
	part = Part.TITLE
	_command = Command.NONE
	show_scene(Rr3Assets.SNEAK_PEEK_TITLE_PALETTE, Rr3Assets.SNEAK_PEEK_TITLE_BACKGROUND)
	if module.session.voice_enabled():
		_voices = [[Rr3Assets.SNEAK_PEEK_TITLE_VOICE_DELAY_TICKS, Rr3Assets.SNEAK_PEEK_TITLE_VOICES[level]]]
	return await sequence.wait_ticks_unless(Rr3Assets.SNEAK_PEEK_TITLE_WAIT_TICKS, func(): return _command != Command.NONE)

func _play(movie_scene: Dictionary) -> bool:
	_clear_scene()
	part = Part.MOVIE
	scene = movie_scene
	_command = Command.NONE
	show_scene(scene.palette, scene.background)
	if module.session.voice_enabled():
		_voices = scene.voices.duplicate()
	if scene.loop != "":
		loop_actor = _sheet_actor(scene.loop, 0)
	for ii in scene.sheets.size():
		sheet_index = ii
		var previous = actor
		actor = _sheet_actor(scene.sheets[ii], 1)
		release_actor(previous)
		if not await sequence.until(func(): return _command != Command.NONE or _is_done(actor)):
			return false
		if _command != Command.NONE:
			return true
	return await sequence.until(func(): return _command != Command.NONE or _is_quiet())

func _sheet_actor(sheet_key: String, layer: int) -> TlcActor:
	var sheet_actor = TlcActor.new()
	sheet_actor.load_sheet(Rr3SheetPoses.layered(stage.pack.sheet(sheet_key)))
	add_actor(sheet_actor, layer)
	sheet_actor.screen_callback.connect(_on_sheet_sound)
	sheet_actor.play(Rr3Assets.SheetTrack.FIRST)
	return sheet_actor

func _is_done(sheet_actor: TlcActor) -> bool:
	return sheet_actor.state == TlcActor.ActorState.STOPPED and not sheet_actor.is_active()

func _is_quiet() -> bool:
	return _voices.is_empty() and not _is_sounding(_voice) and not _is_sounding(_effect)

func _is_sounding(key: String) -> bool:
	return key != "" and sound_channel().is_playing_key(key)

func _clear_scene() -> void:
	release_actor(actor)
	release_actor(loop_actor)
	actor = null
	loop_actor = null
	_voices.clear()
	_voice = ""
	_voice_wait = 0
	_effect = ""
	stop_sound()

func _on_sheet_sound(code: int, event: TlcAnimationEvent) -> void:
	if code != Rr3Assets.EVENT_SOUND_START:
		return
	var key = module.bank_sound(Rr3Assets.SNEAK_PEEK_BOARD_BANK, event.offset_x)
	if key != "":
		_effect = key
		sound_channel().stop()
		sound_channel().play(key, EFFECT_PRIORITY, TlcSoundChannel.Category.EFFECT)
