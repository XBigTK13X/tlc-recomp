extends Rr1Screen

enum Line { WELCOME, RABBIT_SECOND, RABBIT_THIRD, RABBIT_IN_DOORWAY, DURING_MAT_SWING, DURING_MAT_SWING_SECOND, MAT_LANDED_FIRST, MAT_LANDED_SECOND, MAT_LANDED_THIRD, MAT_LANDED_FOURTH, RABBIT_CLOSING }

const RABBIT_LAYER = 10
const RABBIT_HEAD_LAYER = 11
const CLOSING_HEAD_LAYER = 10
const MAT_LAYER = 20
const MAT_HEAD_LAYER = 21
const SKIP_SPOT = "skip"

var rabbit: TlcActor = null
var rabbit_head: TlcActor = null
var closing_head: TlcActor = null
var mat: TlcActor = null
var mat_head: TlcActor = null

func enter() -> void:
	show_scene(Rr1Assets.ENTRANCE_PALETTE, Rr1Assets.ENTRANCE_BACKGROUND)
	rabbit = create_actor(Rr1Assets.ENTRANCE_RABBIT_IN_DOORWAY, RABBIT_LAYER)
	rabbit.resume()
	rabbit_head = create_placed_actor(Rr1Assets.ENTRANCE_RABBIT_TALKING_HEAD, RABBIT_HEAD_LAYER, Rr1Assets.ENTRANCE_RABBIT_TALKING_HEAD_POSITION)
	rabbit.link_to(rabbit_head)
	rabbit_head.link_to(rabbit)
	closing_head = create_placed_actor(Rr1Assets.ENTRANCE_RABBIT_CLOSING_HEAD, CLOSING_HEAD_LAYER, Rr1Assets.ENTRANCE_RABBIT_CLOSING_HEAD_POSITION)
	mat = create_actor(Rr1Assets.ENTRANCE_MAT_SWINGS_DOWN, MAT_LAYER)
	mat_head = create_placed_actor(Rr1Assets.ENTRANCE_MAT_TALKING_HEAD, MAT_HEAD_LAYER, Rr1Assets.ENTRANCE_MAT_TALKING_HEAD_POSITION)
	hotspots.add_rect(SKIP_SPOT, FULL_SCREEN)
	start_script(_play_welcome)

func exit() -> void:
	stop_sound()

func on_hotspot(spot_name: String) -> void:
	if spot_name == SKIP_SPOT:
		module.show_sign_in()

func on_key(keycode: Key) -> void:
	if keycode == KEY_ESCAPE:
		module.show_sign_in()

func _say(line: Line) -> bool:
	return await say_line(Rr1Assets.ENTRANCE_DIALOGUE[line])

func _play_welcome() -> void:
	rabbit_head.resume()
	rabbit.resume()
	for line in [Line.WELCOME, Line.RABBIT_SECOND, Line.RABBIT_THIRD]:
		if not await _say(line):
			return
	rabbit_head.hide_actor()
	rabbit.resume()
	if not await _say(Line.RABBIT_IN_DOORWAY):
		return
	mat.resume()
	for line in [Line.DURING_MAT_SWING, Line.DURING_MAT_SWING_SECOND]:
		if not await _say(line):
			return
	rabbit.resume()
	if not await sequence.until_held(mat):
		return
	mat.resume()
	mat_head.resume()
	if not await _say(Line.MAT_LANDED_FIRST):
		return
	if not await sequence.until_held(mat):
		return
	if not await _say(Line.MAT_LANDED_SECOND):
		return
	mat.resume()
	if not await _say(Line.MAT_LANDED_THIRD):
		return
	mat_head.resume()
	if not await _say(Line.MAT_LANDED_FOURTH):
		return
	mat_head.reset()
	rabbit.resume()
	if not await sequence.until_held(rabbit):
		return
	rabbit.resume()
	closing_head.resume()
	if not await _say(Line.RABBIT_CLOSING):
		return
	module.show_sign_in()
