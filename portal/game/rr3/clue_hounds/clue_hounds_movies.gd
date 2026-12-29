class_name Rr3ClueHoundsMovies
extends Rr3Screen

enum Kind { INTRO, DEADLINE }
enum Command { NONE, SKIP, SKIP_ALL }

const EFFECT_PRIORITY = 4

var kind: Kind = Kind.INTRO
var old_level = 0
var actor: TlcActor = null
var script_data: Dictionary = {}
var movie_tick = 0
var _command: Command = Command.NONE
var _voices: Array[String] = []
var _voice = ""
var _effect = ""
var _cues: Array = []

func enter() -> void:
	stop_sound()
	module.host.use_music_player().stop()
	start_script(_run)

func exit() -> void:
	stop_sound()

func zone_at(point: Vector2i) -> String:
	if Rr3Assets.ACTIVITY_BACK_RECT.has_point(point):
		return "back"
	return ANYWHERE_ZONE

func on_pointer(event: InputEventMouse) -> bool:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if Rr3Assets.ACTIVITY_BACK_RECT.has_point(Vector2i(event.position)):
			_leave()
		else:
			_command = Command.SKIP
	return true

func on_key(keycode: Key) -> void:
	match keycode:
		KEY_ENTER, KEY_KP_ENTER:
			_command = Command.SKIP
		KEY_SPACE:
			_command = Command.SKIP_ALL
		KEY_ESCAPE:
			_leave()

func on_tick() -> void:
	if actor == null:
		return
	while not _cues.is_empty() and _cues[0][0] <= movie_tick:
		_play_cue(_cues.pop_front()[1])
	movie_tick += 1
	if not _voices.is_empty() and (_voice == "" or not sound_channel().is_playing_key(_voice)):
		_voice = _voices.pop_front()
		start_line(_voice)

func _leave() -> void:
	sequence.cancel()
	actor = null
	stop_sound()
	module.show_main_menu()

func _run() -> void:
	if kind == Kind.INTRO:
		if not await _play(Rr3Assets.CLUE_HOUNDS_INTRO_MOVIES[_level()], module.session.voice_enabled()):
			return
	elif not await _run_deadline():
		return
	_clear_movie()
	module.show_clue_board()

func _run_deadline() -> bool:
	var levels = Rr3ClueHoundsRules.movie_levels(old_level)
	var scripts: Array = []
	for ii in maxi(1, levels.size() - 1):
		scripts.append(Rr3Assets.CLUE_HOUNDS_DEADLINE_MOVIES[levels[ii] - 1])
	scripts.append(Rr3Assets.CLUE_HOUNDS_INTRO_MOVIES[levels.back()])
	for movie_script in scripts:
		if not await _play(movie_script, false):
			return false
		if _command == Command.SKIP_ALL:
			break
	return true

func _level() -> int:
	return module.level(Rr3Session.activity_name(Rr3Assets.Activity.CLUE_HOUNDS))

func _play(movie_script: Dictionary, voiced: bool) -> bool:
	_clear_movie()
	stop_sound()
	script_data = movie_script
	_command = Command.NONE
	movie_tick = 0
	_voice = ""
	_effect = ""
	_voices.clear()
	_cues.clear()
	if voiced:
		for sound_id in movie_script.voices:
			_voices.append(Rr3Assets.clue_host_voice(sound_id))
	else:
		_cues = movie_script.cues.duplicate()
	show_scene(movie_script.palette, movie_script.background)
	actor = create_actor(movie_script.sheet, 0)
	actor.play(Rr3Assets.SheetTrack.FIRST)
	return await sequence.until(func(): return _command != Command.NONE or _is_done())

func _is_done() -> bool:
	if not actor.is_finished() or not _cues.is_empty():
		return false
	return _voices.is_empty() and not _is_sounding(_voice) and not _is_sounding(_effect)

func _is_sounding(key: String) -> bool:
	return key != "" and sound_channel().is_playing_key(key)

func _clear_movie() -> void:
	if actor != null:
		release_actor(actor)
		actor = null
		stage.clear_stamped_cels()

func _play_cue(value: int) -> void:
	var key = module.bank_sound(Rr3Assets.CLUE_HOUNDS_MOVIE_BANK, value & ~Rr3Assets.CLUE_HOUNDS_CUE_STOP)
	var channel = sound_channel()
	if value & Rr3Assets.CLUE_HOUNDS_CUE_STOP:
		if channel.is_playing_key(key):
			channel.stop()
	elif key != "":
		_effect = key
		channel.stop()
		channel.play(key, EFFECT_PRIORITY, TlcSoundChannel.Category.EFFECT)
