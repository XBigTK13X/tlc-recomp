class_name Rr2MatchIntroScreen
extends Rr2Screen

const SKIP_SPOT = "skip"

var rabbit: TlcActor = null
var _leaving = false

func enter() -> void:
	show_scene(Rr2Assets.MATCH_INTRO_PALETTE, Rr2Assets.MATCH_INTRO_BACKGROUND)
	stage.set_actor_step_milliseconds(Rr2Assets.MATCH_INTRO_STEP_MILLISECONDS)
	rabbit = create_placed_actor(Rr2Assets.MATCH_INTRO_RABBIT, Rr2Assets.MATCH_INTRO_RABBIT_LAYER, Rr2Assets.MATCH_INTRO_RABBIT_POSITION)
	rabbit.play(Rr2Assets.SheetTrack.FIRST)
	stop_sound()
	var channel: TlcSoundChannel = sound_channel()
	if not channel.is_category_muted(TlcSoundChannel.Category.EFFECT):
		channel.play(Rr2Assets.MATCH_INTRO_SOUND, LINE_PRIORITY, TlcSoundChannel.Category.EFFECT)
	hotspots.add_rect(SKIP_SPOT, FULL_SCREEN)

func exit() -> void:
	stop_sound()
	stage.set_actor_step_ticks(1)

func on_tick() -> void:
	if rabbit.state == TlcActor.ActorState.HELD and not sound_channel().is_playing():
		_start_play()

func on_hotspot(_spot_name: String) -> void:
	_start_play()

func on_key(keycode: Key) -> void:
	if keycode == KEY_ESCAPE:
		_leaving = true
		stop_sound()
		module.show_main_menu()
	elif keycode == KEY_ENTER or keycode == KEY_KP_ENTER:
		_start_play()

func _start_play() -> void:
	if _leaving:
		return
	_leaving = true
	module.show_match()
