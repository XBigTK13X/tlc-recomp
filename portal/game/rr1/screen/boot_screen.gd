extends Rr1Screen

const COMET_LAYER = 0
const BANNER_PAUSE_MS = 3000

var comet: TlcActor = null

func enter() -> void:
	show_scene(Rr1Assets.BOOT_PALETTE, Rr1Assets.BOOT_BACKGROUND)
	comet = create_actor(Rr1Assets.BOOT_COMET_AND_BANNER, COMET_LAYER)
	comet.resume()
	start_script(_play_banner)

func _play_banner() -> void:
	if not await sequence.until_held(comet):
		return
	if not await sequence.wait_ms(BANNER_PAUSE_MS):
		return
	module.show_walk_up()
