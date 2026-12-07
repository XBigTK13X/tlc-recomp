extends Rr2IntroScreen

var logo: TlcActor = null

func enter() -> void:
	super()
	show_scene(Rr2Assets.BOOT_PALETTE, Rr2Assets.BOOT_BACKGROUND)
	stage.set_actor_step_ticks(Rr2Assets.BOOT_STEP_TICKS)
	logo = create_placed_actor(Rr2Assets.BOOT_LOGO, Rr2Assets.BOOT_LOGO_LAYER, Rr2Assets.BOOT_LOGO_POSITION)
	logo.play(Rr2Assets.SheetTrack.FIRST)
	play_sound(Rr2Assets.BOOT_LOGO_SOUND, TlcSoundChannel.Category.EFFECT)
	start_script(_run_script)

func advance() -> void:
	module.show_title_presents()

func _run_script() -> void:
	if not await sequence.until_held(logo):
		return
	if not await sequence.wait_ms(Rr2Assets.BOOT_PAUSE_MILLISECONDS):
		return
	advance()
