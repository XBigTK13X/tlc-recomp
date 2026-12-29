class_name Rr3PressMovie
extends Rr3Screen

const EFFECT_PRIORITY = 4

var movie: Array[Rr3SequenceActor] = []
var _skipped = false

func enter() -> void:
	stop_sound()
	module.host.use_music_player().stop()
	start_script(_run)

func exit() -> void:
	stop_sound()

func asks_on_back() -> bool:
	return true

func ask_to_leave() -> void:
	sequence.cancel()
	stop_sound()
	module.show_main_menu()

func zone_at(point: Vector2i) -> String:
	return ANYWHERE_ZONE

func on_pointer(event: InputEventMouse) -> bool:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_skipped = true
	return true

func on_key(keycode: Key) -> void:
	match keycode:
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			_skipped = true
		KEY_ESCAPE:
			ask_to_leave()

func _run() -> void:
	show_scene(Rr3Assets.PRESS_MOVIE_PALETTE, Rr3Assets.PRESS_MOVIE_BACKGROUND)
	for sheet_key in Rr3Assets.PRESS_MOVIE_SHEETS:
		var actor = Rr3SequenceActor.create(stage.pack.sheet(sheet_key))
		add_actor(actor, 0)
		movie.append(actor)
	_start_sound()
	for actor in movie:
		actor.start()
	if not await sequence.until(func(): return _skipped or movie.any(func(actor): return actor.is_finished())):
		return
	stop_sound()
	module.show_press_board()

func _start_sound() -> void:
	var key = module.bank_sound(Rr3Assets.PRESS_MOVIE_BANK, Rr3Assets.PRESS_MOVIE_BANK_ENTRY)
	if key != "":
		sound_channel().play(key, EFFECT_PRIORITY, TlcSoundChannel.Category.EFFECT)
