extends RefCounted

const DinerEntranceRoutes = preload("res://testing/suites/rrk_exit_route_diner_entrance.gd")

const ROUTES = ["lake_walk", "lake_cut", "lake_paddle", "lake_greeting", "lake_click", "lake_campsite", "lake_site", "lake_library"]
const FIRST_VISIT_ROUTES = ["lake_walk", "lake_cut", "lake_paddle"]

static func prepare(session: RrkSession, route: String) -> void:
	if not route in FIRST_VISIT_ROUTES:
		session.mark_visited(RrkLakeEntrance.VISITED_INDEX)

static func open(module: RrkModule, _route: String) -> Callable:
	return module.replace_screen.bind("entrance", 5)

static func reach(entrance: RrkEntranceScreen, pool: TlcSoundPool, route: String) -> bool:
	var scene: RrkLakeEntrance = entrance.scene
	if route == "lake_walk":
		return entrance.locked and scene.mattie.playing
	if route == "lake_cut":
		return DinerEntranceRoutes.play(entrance, pool, func(): return entrance.cursor_hidden)
	if route == "lake_paddle":
		return DinerEntranceRoutes.play(entrance, pool, func(): return scene.paddler.playing)
	if route == "lake_greeting":
		return DinerEntranceRoutes.play(entrance, pool, func(): return scene.talkers.reader_host.active)
	if not DinerEntranceRoutes.play(entrance, pool, func(): return not entrance.locked):
		return false
	if route == "lake_click":
		entrance.on_hotspot(RrkLakeEntrance.READER_SPOT)
		return scene.talkers.reader_clicked.active
	var spots = {"lake_campsite": RrkEntranceScreen.CAMPSITE_SPOT, "lake_site": RrkEntranceScreen.SITE_SPOT, "lake_library": RrkEntranceScreen.LEARN_SPOT}
	entrance.on_hotspot(spots[route])
	return entrance.leaving
