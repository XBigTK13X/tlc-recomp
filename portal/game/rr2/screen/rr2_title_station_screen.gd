extends Rr2IntroScreen

var rabbit: TlcActor = null

func enter() -> void:
	super()
	show_scene(Rr2Assets.TITLE_STATION_PALETTE, Rr2Assets.TITLE_STATION_BACKGROUND)
	stage.set_actor_step_ticks(Rr2Assets.TITLE_STEP_TICKS)
	rabbit = create_placed_actor(Rr2Assets.TITLE_STATION_RABBIT_RUNS_IN, Rr2Assets.TITLE_RABBIT_LAYER, Rr2Assets.TITLE_STATION_RABBIT_POSITION)
	rabbit.play(Rr2Assets.SheetTrack.FIRST)
	start_script(_run_script)

func advance() -> void:
	module.show_sign_in()

func _run_script() -> void:
	play_sound(Rr2Assets.TITLE_STATION_SPEECH, TlcSoundChannel.Category.SPEECH)
	if not await wait_held(rabbit):
		return
	if not await sequence.wait_ms(Rr2Assets.TITLE_STATION_PAUSE_MILLISECONDS):
		return
	if not await wait_sound_end():
		return
	advance()
