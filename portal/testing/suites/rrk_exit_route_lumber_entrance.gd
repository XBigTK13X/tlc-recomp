extends RefCounted

const DinerEntranceRoutes = preload("res://testing/suites/rrk_exit_route_diner_entrance.gd")

const ROUTES = ["lumber_conversation", "lumber_cut", "lumber_greeting", "lumber_click", "lumber_campsite", "lumber_site"]

static func prepare(session: RrkSession, route: String) -> void:
	if not route in ["lumber_conversation", "lumber_cut"]:
		session.mark_visited(RrkLumberEntrance.VISITED_INDEX)

static func open(module: RrkModule, route: String) -> Callable:
	if route == "lumber_campsite":
		var side = RrkEntranceRules.Arrival.SKILL_SITE
		return module.show_entrance.bind(3, side, side, false)
	return module.replace_screen.bind("entrance", 3)

static func reach(entrance: RrkEntranceScreen, pool: TlcSoundPool, route: String) -> bool:
	var scene: RrkLumberEntrance = entrance.scene
	if route == "lumber_conversation":
		return DinerEntranceRoutes.play(entrance, pool, func(): return scene.lines.babs_intro.active)
	if route == "lumber_cut":
		return DinerEntranceRoutes.play(entrance, pool, func(): return entrance.cursor_hidden)
	if route == "lumber_greeting":
		return DinerEntranceRoutes.play(entrance, pool, func(): return scene.lines.babs_welcome.active)
	if not DinerEntranceRoutes.play(entrance, pool, func(): return not entrance.locked):
		return false
	if route == "lumber_click":
		entrance.on_hotspot(RrkLumberEntrance.BABS_SPOT)
		return scene.talkers.babs.active
	entrance.on_hotspot(RrkEntranceScreen.CAMPSITE_SPOT if route == "lumber_campsite" else RrkEntranceScreen.SITE_SPOT)
	return entrance.leaving
