class_name Rr3ScoopMovies
extends Rr3Screen

enum Kind { INTRO, DEADLINE }
enum Command { NONE, SKIP, SKIP_ALL }

const SKIP_SPOT = "skip"
const EFFECT_PRIORITY = 4

var kind: Kind = Kind.INTRO
var old_level = 0
var rules: Rr3ScoopRules = null
var variant = 0
var movie: Array[TlcActor] = []
var _command: Command = Command.NONE
var _effect_key = ""

func enter() -> void:
	stop_sound()
	module.host.use_music_player().stop()
	rules = Rr3ScoopRules.create(module.level(Rr3Session.activity_name(Rr3Assets.Activity.SCOOP)), module.words(), stage.random)
	hotspots.add_rect(SKIP_SPOT, FULL_SCREEN)
	start_script(_run)

func exit() -> void:
	stop_sound()
	module.host.use_music_player().stop()

func on_hotspot(spot_name: String) -> void:
	if spot_name == SKIP_SPOT:
		_command = Command.SKIP

func on_key(keycode: Key) -> void:
	match keycode:
		KEY_ENTER, KEY_KP_ENTER:
			_command = Command.SKIP
		KEY_SPACE:
			_command = Command.SKIP_ALL
		KEY_ESCAPE:
			sequence.cancel()
			module.show_main_menu()

func _run() -> void:
	if kind == Kind.INTRO:
		if not await _run_intro():
			return
	elif not await _run_deadline():
		return
	_clear_movie()
	stop_sound()
	module.host.use_music_player().stop()
	module.show_scoop_board()

func _run_intro() -> bool:
	show_scene(Rr3Assets.SCOOP_INTRO_FIRST_PALETTE, Rr3Assets.SCOOP_INTRO_FIRST_BACKGROUND)
	if not await _play_movie([Rr3Assets.SCOOP_INTRO_FIRST_MOVIE], Rr3Assets.SCOOP_INTRO_FIRST_SOUND_BASE):
		return false
	if _command == Command.SKIP_ALL:
		return true
	_clear_movie()
	_start_second_part()
	if not await _play_variant(0):
		return false
	if _command != Command.NONE:
		return true
	variant = rules.pick_intro_variant()
	return await _play_variant(variant)

func _run_deadline() -> bool:
	_start_second_part()
	for deadline_variant in Rr3ScoopRules.deadline_variants(old_level):
		variant = deadline_variant
		if not await _play_variant(variant):
			return false
		if _command != Command.NONE:
			break
	return true

func _start_second_part() -> void:
	stop_sound()
	module.host.use_music_player().play(Rr3Assets.SCOOP_MUSIC, true)
	show_scene(Rr3Assets.SCOOP_MOVIE_PALETTE, Rr3Assets.SCOOP_MOVIE_BACKGROUND)

func _play_variant(movie_variant: int) -> bool:
	var shifted = Rr3ScoopRules.movie_sound_base_is_shifted(movie_variant)
	var sound_base = Rr3Assets.SCOOP_MOVIE_SHIFTED_SOUND_BASE if shifted else 0
	return await _play_movie([Rr3Assets.SCOOP_MOVIE_FRAME, Rr3Assets.SCOOP_MOVIE_VARIANTS[movie_variant]], sound_base)

func _play_movie(sheet_keys: Array, sound_base: int) -> bool:
	_clear_movie()
	_command = Command.NONE
	for sheet_key in sheet_keys:
		var actor = TlcActor.new()
		actor.load_sheet(Rr3SheetPoses.layered(stage.pack.sheet(sheet_key)))
		add_actor(actor, 0)
		actor.screen_callback.connect(_on_sheet_sound.bind(sound_base))
		movie.append(actor)
	for actor in movie.duplicate():
		actor.play(Rr3Assets.SheetTrack.FIRST)
	return await sequence.until(func(): return _command != Command.NONE or movie.any(_is_done))

func _is_done(actor: TlcActor) -> bool:
	return actor.state == TlcActor.ActorState.STOPPED and not actor.is_active()

func _clear_movie() -> void:
	for actor in movie:
		release_actor(actor)
	movie.clear()

func _on_sheet_sound(code: int, event: TlcAnimationEvent, sound_base: int) -> void:
	var channel = sound_channel()
	if code == Rr3Assets.EVENT_SOUND_STOP:
		if channel.is_playing_key(_effect_key):
			channel.stop()
		return
	if code != Rr3Assets.EVENT_SOUND_START:
		return
	_effect_key = module.bank_sound(Rr3Assets.SCOOP_MOVIE_BANK, event.offset_x + sound_base)
	if _effect_key != "":
		channel.play(_effect_key, EFFECT_PRIORITY, TlcSoundChannel.Category.EFFECT)
