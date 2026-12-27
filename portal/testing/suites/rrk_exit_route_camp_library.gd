extends RefCounted

const Phase = RrkCampLibraryScreen.Phase
const INTRO_ROUTE = "library_intro"
const ROUTES = [INTRO_ROUTE, "library_characters", "library_question", "library_turn", "library_read_back", "library_end_page", "library_preview", "library_reading", "library_leaving"]
const STEP_LIMIT = 120
const FRAME_MILLISECONDS = 100
const STORY = [0, 1, 2, 0, 1]

static func reach(screen: RrkCampLibraryScreen, pool: TlcSoundPool, route: String) -> bool:
	match route:
		INTRO_ROUTE:
			return _play(screen, pool, func(): return screen.talker.active)
		"library_leaving":
			screen.on_hotspot(RrkCampLibraryScreen.SPOT_LEAVE)
			return screen.phase == Phase.LEAVING
		"library_reading":
			screen.on_hotspot(RrkCampLibraryShelf.SPOT_STORY_BOOK + "0")
			return screen.phase == Phase.READING
	screen.on_hotspot(RrkCampLibraryScreen.SPOT_BOOK)
	if route == "library_characters":
		return screen.phase == Phase.CHOOSE_CHARACTER
	if not _play(screen, pool, func(): return not screen.hotspots.input_locked):
		return false
	screen.on_hotspot(RrkCampLibraryPages.SPOT_CHARACTER + str(STORY[0]))
	if not _play(screen, pool, func(): return screen.phase == Phase.PAGE):
		return false
	if route == "library_question":
		return screen.narrator.active
	for page in RrkCampLibraryRules.PAGE_COUNT:
		if not _play(screen, pool, func(): return not screen.hotspots.input_locked):
			return false
		screen.on_hotspot(RrkCampLibraryPages.SPOT_OPTION + str(STORY[page + 1]))
		screen.on_hotspot(RrkCampLibraryPages.SPOT_RIGHT)
		if route == "library_turn":
			return screen.pages.turning
	if route == "library_read_back":
		return screen.phase == Phase.READ_BACK
	if not _play(screen, pool, func(): return screen.phase == Phase.END_PAGE and not screen.hotspots.input_locked):
		return false
	if route == "library_preview":
		screen.on_hotspot(RrkCampLibraryReader.SPOT_PRINT)
		return screen.printer.job.is_open()
	return true

static func _play(screen: RrkCampLibraryScreen, pool: TlcSoundPool, condition: Callable) -> bool:
	for ii in STEP_LIMIT:
		if condition.call():
			return true
		screen.advance_animation(FRAME_MILLISECONDS)
		if screen.narrator.active:
			pool.stop(screen.narrator.handle)
	return condition.call()
