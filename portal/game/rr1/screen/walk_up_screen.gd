extends Rr1Screen

const FACTORY_LAYER = 10
const RABBIT_LAYER = 0
const PAUSE_BEFORE_RABBIT_MS = 500
const SKIP_SPOT = "skip"

var factory: TlcActor = null
var rabbit: TlcActor = null

func enter() -> void:
	show_scene(Rr1Assets.WALK_UP_PALETTE, Rr1Assets.WALK_UP_BACKGROUND)
	var copyright = module.copyright_text()
	create_text_label(Rr1Assets.COPYRIGHT_FONT, copyright, Rr1Assets.COPYRIGHT_SHADOW_INK, Rr1Assets.COPYRIGHT_SHADOW_POSITION, TlcTextLabel.Alignment.CENTER)
	create_text_label(Rr1Assets.COPYRIGHT_FONT, copyright, Rr1Assets.COPYRIGHT_TEXT_INK, Rr1Assets.COPYRIGHT_TEXT_POSITION, TlcTextLabel.Alignment.CENTER)
	factory = create_placed_actor(Rr1Assets.WALK_UP_FACTORY, FACTORY_LAYER, Rr1Assets.WALK_UP_FACTORY_POSITION)
	factory.resume()
	rabbit = create_actor(Rr1Assets.WALK_UP_RABBIT, RABBIT_LAYER)
	hotspots.add_rect(SKIP_SPOT, FULL_SCREEN)
	start_script(_play_walk_up)

func exit() -> void:
	stop_sound()

func on_hotspot(spot_name: String) -> void:
	if spot_name == SKIP_SPOT:
		module.show_entrance()

func on_key(keycode: Key) -> void:
	if keycode == KEY_ESCAPE:
		module.show_entrance()

func _play_walk_up() -> void:
	start_line(Rr1Assets.WALK_UP_SPEECH)
	factory.resume()
	if not await sequence.until_held(factory):
		return
	if not await sequence.wait_ms(PAUSE_BEFORE_RABBIT_MS):
		return
	rabbit.resume()
	if not await sequence.until_held(rabbit):
		return
	if not await sequence.until_sound_idle():
		return
	module.show_entrance()
