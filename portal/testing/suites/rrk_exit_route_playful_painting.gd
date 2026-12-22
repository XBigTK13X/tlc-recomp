extends RefCounted

const ROUTES = ["paint_intro", "paint_painted", "paint_preview"]
const COLOR_SPOT = "color_1"

static func reach(screen: RrkPlayfulPaintingScreen, route: String) -> bool:
	if route == "paint_intro":
		return screen.intro_step != RrkPlayfulPaintingScreen.NOT_IN_INTRO
	if route == "paint_painted":
		screen.on_hotspot(COLOR_SPOT)
		screen.on_hotspot(RrkPlayfulPaintingScreen.RIGHT_SPOT)
		return screen.rules.color == 1 and screen.rules.picture == 1
	screen.session().set_printing_enabled(true)
	screen.begin_print()
	return screen.print_job.is_open()
