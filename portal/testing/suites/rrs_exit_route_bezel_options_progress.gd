extends RefCounted

const PLAYER = "Exit Route"
const STEP_MILLISECONDS = 84
const SLIDE_MILLISECONDS = 34
const PRESS_MILLISECONDS = 126
const SLIDE_STEPS = 8
const STEP_LIMIT = 200
const ROUTES = ["bezel_sliding_in", "bezel_open", "bezel_speaking", "bezel_sliding_out", "options_board", "options_page_one", "options_page_seven", "options_picture", "options_slides", "options_change_player", "progress_counting", "progress_speaking", "progress_waiting", "progress_options"]
const PAGE_ACTIONS = {"options_page_one": ["help"], "options_page_seven": ["help", "third_chapter"], "options_picture": ["picture"], "options_slides": ["slides"], "options_change_player": ["change_player"]}

static func reach(module: RrsModule, clock: TlcClock, route: String) -> bool:
	var session = module.session
	for player_name in session.profile_names():
		session.delete_profile(player_name)
	session.add_player(PLAYER)
	session.world_opened()
	if route.begins_with("progress"):
		return _reach_progress(module, clock, route)
	module.replace_screen("tower_room")
	clock.step_ticks(2)
	module.show_screen("bezel" if route.begins_with("bezel") else "options")
	clock.step_ticks(2)
	if route.begins_with("bezel"):
		return _reach_bezel(module, clock, route)
	var options = module.flow.top_screen() as RrsOptions
	if options == null:
		return false
	for action in PAGE_ACTIONS.get(route, []):
		options._press(action)
		clock.advanced.emit(PRESS_MILLISECONDS)
		clock.advanced.emit(PRESS_MILLISECONDS)
	match route:
		"options_page_one":
			return options.pages.is_open and options.pages.pages.page == 1
		"options_page_seven":
			return options.pages.is_open and options.pages.pages.page == 7
		"options_picture", "options_slides":
			return options.picture_show.is_open()
		"options_change_player":
			return options.locked
	return true

static func _reach_bezel(module: RrsModule, clock: TlcClock, route: String) -> bool:
	var bezel = module.flow.top_screen() as RrsBezel
	if bezel == null:
		return false
	if route == "bezel_sliding_in":
		return bezel.state == RrsBezel.State.SLIDING_IN
	for ii in SLIDE_STEPS:
		clock.advanced.emit(SLIDE_MILLISECONDS)
	if route == "bezel_speaking":
		bezel.say(str(bezel.table.points.sound))
		return module.host.sound_pool.is_active(module.sound_handles.get(bezel.line_key, TlcSoundPool.NO_HANDLE))
	if route == "bezel_sliding_out":
		bezel.slide_out()
		return bezel.state == RrsBezel.State.SLIDING_OUT
	return bezel.state == RrsBezel.State.OPEN

static func _reach_progress(module: RrsModule, clock: TlcClock, route: String) -> bool:
	module.session.record().merge({"activity_points": 40, "points_earned": 80, "points_possible": 100}, true)
	module.replace_screen("progress")
	clock.step_ticks(2)
	var screen = module.flow.base_screen() as RrsProgressScreen
	if screen == null:
		return false
	clock.advanced.emit(PRESS_MILLISECONDS)
	if route == "progress_counting":
		return screen.phase == RrsProgressScreen.Phase.COUNTING
	if route == "progress_options":
		module.show_screen("options")
		clock.step_ticks(2)
		return module.flow.top_screen() is RrsOptions
	for ii in STEP_LIMIT:
		if screen.phase != RrsProgressScreen.Phase.COUNTING:
			break
		clock.advanced.emit(STEP_MILLISECONDS)
	if route == "progress_speaking":
		return screen.phase == RrsProgressScreen.Phase.SPEAKING
	for ii in STEP_LIMIT:
		if screen.phase == RrsProgressScreen.Phase.WAITING:
			return true
		module.host.sound_pool.stop_all()
		clock.advanced.emit(STEP_MILLISECONDS)
	return false
