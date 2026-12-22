extends RefCounted

const ROUTES = ["diner_conversation", "diner_cut", "diner_welcome", "diner_campsite", "diner_site"]
const FRAME_MILLISECONDS = 125
const FRAME_LIMIT = 600

static func prepare(session: RrkSession, route: String) -> void:
	if not route in ["diner_conversation", "diner_cut"]:
		session.mark_visited(RrkDinerEntrance.VISITED_INDEX)

static func reach(entrance: RrkEntranceScreen, pool: TlcSoundPool, route: String) -> bool:
	var scene: RrkDinerEntrance = entrance.scene
	if route == "diner_conversation":
		return scene.talkers.greeting_one.active
	if route == "diner_cut":
		return play(entrance, pool, func(): return entrance.cursor_hidden)
	if route == "diner_welcome":
		return play(entrance, pool, func(): return scene.talkers.pierre.active)
	if not play(entrance, pool, func(): return not entrance.locked):
		return false
	entrance.on_hotspot(RrkEntranceScreen.CAMPSITE_SPOT if route == "diner_campsite" else RrkEntranceScreen.SITE_SPOT)
	return entrance.leaving

static func play(entrance: RrkEntranceScreen, pool: TlcSoundPool, condition: Callable) -> bool:
	for ii in FRAME_LIMIT:
		if condition.call():
			return true
		entrance.advance_animation(FRAME_MILLISECONDS)
		for handle in pool.playing_handles():
			if not condition.call():
				pool.stop(handle)
	return condition.call()
