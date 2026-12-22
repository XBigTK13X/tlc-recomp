extends RefCounted

const ROUTES = ["scrapbook_intro", "scrapbook_carrying", "scrapbook_switched", "scrapbook_preview"]
const WINTER_SPOT = "winter"

static func reach(screen: RrkSeasonsScrapbookScreen, route: String) -> bool:
	if route == "scrapbook_intro":
		return screen.intro_step != RrkSeasonsScrapbookScreen.NOT_IN_INTRO
	if route == "scrapbook_carrying":
		var item: RrkAnimationPlayer = screen.board.tray[0]
		var region = item.cel_regions[item.current_cel]
		for row in region.size.y:
			for column in region.size.x:
				if screen.board.pick_up(item.cel_origin + Vector2i(column, row)):
					return true
		return false
	if route == "scrapbook_switched":
		screen.on_hotspot(WINTER_SPOT)
		return screen.rules.season == RrkSeasonsScrapbookRules.Season.WINTER
	screen.session().set_printing_enabled(true)
	screen.begin_print()
	return screen.print_job.is_open()
