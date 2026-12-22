extends RefCounted

const DinerEntranceRoutes = preload("res://testing/suites/rrk_exit_route_diner_entrance.gd")

const ROUTES = ["paint_conversation", "paint_cut", "paint_goodbye", "paint_greeting", "paint_click", "paint_campsite", "paint_site"]
const FIRST_VISIT_ROUTES = ["paint_conversation", "paint_cut", "paint_goodbye"]

static func prepare(session: RrkSession, route: String) -> void:
	if not route in FIRST_VISIT_ROUTES:
		session.mark_visited(RrkPaintEntrance.VISITED_INDEX)

static func open(module: RrkModule, route: String) -> Callable:
	if route == "paint_campsite":
		var side = RrkEntranceRules.Arrival.SKILL_SITE
		return module.show_entrance.bind(4, side, side, false)
	return module.replace_screen.bind("entrance", 4)

static func reach(entrance: RrkEntranceScreen, pool: TlcSoundPool, route: String) -> bool:
	var scene: RrkPaintEntrance = entrance.scene
	if route == "paint_conversation":
		return DinerEntranceRoutes.play(entrance, pool, func(): return scene.lines.mattie_greeting_one.active)
	if route == "paint_cut":
		return DinerEntranceRoutes.play(entrance, pool, func(): return entrance.cursor_hidden)
	if route == "paint_goodbye":
		return DinerEntranceRoutes.play(entrance, pool, func(): return scene.lines.baby_goodbye.active)
	if route == "paint_greeting":
		return DinerEntranceRoutes.play(entrance, pool, func(): return scene.lines.baby_later.active)
	if not DinerEntranceRoutes.play(entrance, pool, func(): return not entrance.locked):
		return false
	if route == "paint_click":
		entrance.on_hotspot(RrkPaintEntrance.BABY_SPOT)
		return scene.talkers.baby.active
	entrance.on_hotspot(RrkEntranceScreen.CAMPSITE_SPOT if route == "paint_campsite" else RrkEntranceScreen.SITE_SPOT)
	return entrance.leaving
