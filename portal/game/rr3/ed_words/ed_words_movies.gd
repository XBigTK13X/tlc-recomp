class_name Rr3EdWordsMovies
extends Rr3Screen

enum Kind { INTRO, DEADLINE }
enum Command { NONE, SKIP, SKIP_ALL }

const EFFECT_PRIORITY = 4
const LOOP_LAYER = 0
const SHEET_LAYER = 1

var kind: Kind = Kind.INTRO
var old_level = 0
var scene: Dictionary = {}
var group_index = 0
var movie_actors: Array[TlcActor] = []
var loop_actor: TlcActor = null
var voice = ""
var voice_tail = false
var _command: Command = Command.NONE
var _effect = ""

func enter() -> void:
	stop_sound()
	module.host.use_music_player().stop()
	start_script(_run)

func exit() -> void:
	stop_sound()

func on_pointer(event: InputEventMouse) -> bool:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if kind == Kind.DEADLINE and Rr3Assets.ACTIVITY_BACK_RECT.has_point(Vector2i(event.position)):
			_leave()
		else:
			_command = Command.SKIP
	return true

func on_key(keycode: Key) -> void:
	if keycode == KEY_ESCAPE:
		_leave()
	elif keycode == KEY_SPACE:
		_command = Command.SKIP_ALL
	elif keycode == KEY_ENTER or keycode == KEY_KP_ENTER or voice_tail:
		_command = Command.SKIP

func on_tick() -> void:
	if loop_actor != null and _is_done(loop_actor):
		loop_actor.play(Rr3Assets.SheetTrack.FIRST)

func _leave() -> void:
	sequence.cancel()
	stop_sound()
	module.show_main_menu()

func _run() -> void:
	if kind == Kind.INTRO:
		if not await _run_intro():
			return
	elif not await _run_deadline():
		return
	_clear_scene()
	stop_sound()
	module.show_ed_words_board(kind == Kind.INTRO)

func _run_intro() -> bool:
	var level = module.level(Rr3Session.activity_name(Rr3Assets.Activity.ED_WORDS))
	if module.session.voice_enabled():
		voice = Rr3Assets.ed_words_voice(Rr3Assets.ED_WORDS_INTRO_VOICE_IDS[level])
		start_line(voice)
	if not await _play(Rr3Assets.ED_WORDS_INTRO_MOVIES[level]):
		return false
	if _command != Command.NONE:
		return true
	voice_tail = true
	return await sequence.until(func(): return _command != Command.NONE or not _is_sounding(voice))

func _run_deadline() -> bool:
	var variant = Rr3EdWordsRules.deadline_variant(old_level)
	for deadline_scene in Rr3Assets.ED_WORDS_DEADLINE_MOVIES[variant - 1]:
		if not await _play(deadline_scene):
			return false
		if _command == Command.SKIP_ALL:
			break
	return true

func _play(movie_scene: Dictionary) -> bool:
	_clear_scene()
	scene = movie_scene
	_command = Command.NONE
	show_scene(scene.palette, scene.background)
	if scene.loop != "":
		loop_actor = _sheet_actor(scene.loop, LOOP_LAYER)
	for ii in scene.groups.size():
		group_index = ii
		var previous = movie_actors.duplicate()
		movie_actors.clear()
		for sheet_key in scene.groups[ii]:
			movie_actors.append(_sheet_actor(sheet_key, SHEET_LAYER))
		for old_actor in previous:
			release_actor(old_actor)
		if not await sequence.until(func(): return _command != Command.NONE or movie_actors.all(_is_done)):
			return false
		if _command != Command.NONE:
			return true
	return await sequence.until(func(): return _command != Command.NONE or not _is_sounding(_effect))

func _sheet_actor(sheet_key: String, layer: int) -> TlcActor:
	var sheet_actor = TlcActor.new()
	sheet_actor.load_sheet(Rr3SheetPoses.layered(stage.pack.sheet(sheet_key)))
	add_actor(sheet_actor, layer)
	sheet_actor.screen_callback.connect(_on_sheet_sound)
	sheet_actor.play(Rr3Assets.SheetTrack.FIRST)
	return sheet_actor

func _is_done(sheet_actor: TlcActor) -> bool:
	return sheet_actor.state == TlcActor.ActorState.STOPPED and not sheet_actor.is_active()

func _is_sounding(key: String) -> bool:
	return key != "" and sound_channel().is_playing_key(key)

func _clear_scene() -> void:
	for movie_actor in movie_actors:
		release_actor(movie_actor)
	movie_actors.clear()
	release_actor(loop_actor)
	loop_actor = null

func _on_sheet_sound(code: int, event: TlcAnimationEvent) -> void:
	var channel = sound_channel()
	if code == Rr3Assets.EVENT_SOUND_STOP:
		if channel.is_playing_key(_effect):
			channel.stop()
		return
	if code != Rr3Assets.EVENT_SOUND_START or _is_sounding(voice):
		return
	var key = module.bank_sound(Rr3Assets.ED_WORDS_MOVIE_BANK, event.offset_x)
	if key != "":
		_effect = key
		channel.stop()
		channel.play(key, EFFECT_PRIORITY, TlcSoundChannel.Category.EFFECT)
