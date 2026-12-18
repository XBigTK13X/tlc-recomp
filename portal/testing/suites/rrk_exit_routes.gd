extends "res://testing/suites/shell_exit_routes.gd"

const INTRO_PREFIX = "intro_stage_"
const INTRO_STAGE_COUNT = 13
const SIGN_IN_ROUTES = ["sign_in_leave", "sign_in_remove", "sign_in_replay"]
const PRACTICE_ROUTES = ["practice_leave", "practice_site"]
const CAMPSITE_ROUTES = ["campsite_quit", "campsite_list", "campsite_walk_in", "campsite_owl", "campsite_sign", "campsite_radio"]
const CAMP_ROUTES = ["camp_supplies_list", "camp_level_set", "camp_owl_ride"]
const POP_ROUTES = ["pop_pad", "pop_education", "pop_pending", "progress_hub", "progress_report", "progress_preview"]
const DANCE_HALL_ROUTES = ["dance_hall_idle", "dance_hall_song"]
const QUIT_ROUTES = ["quit_box_yes", "quit_box_no", "quit_box_pop"]
const DIALOG_PROFILE = "Zed"

var module: RrkModule

static func all_routes() -> Array:
	var routes: Array = []
	for stage_number in range(1, INTRO_STAGE_COUNT + 1):
		routes.append(INTRO_PREFIX + str(stage_number))
	routes.append_array(SIGN_IN_ROUTES)
	routes.append_array(PRACTICE_ROUTES)
	routes.append_array(CAMPSITE_ROUTES)
	routes.append_array(CAMP_ROUTES)
	routes.append_array(POP_ROUTES)
	routes.append_array(DANCE_HALL_ROUTES)
	routes.append_array(QUIT_ROUTES)
	return routes

static func route_for_cycle(cycle_index: int) -> String:
	var routes = all_routes()
	return routes[cycle_index % routes.size()]

func leave(portal_host: Node, route: String) -> bool:
	module = portal_host.module
	_begin(portal_host)
	if SIGN_IN_ROUTES.has(route):
		return _leave_sign_in_route(route)
	if PRACTICE_ROUTES.has(route):
		return _leave_practice_route(route)
	if CAMPSITE_ROUTES.has(route):
		return _leave_campsite_route(route)
	if CAMP_ROUTES.has(route):
		return _leave_camp_route(route)
	if POP_ROUTES.has(route):
		return _leave_pop_route(route)
	if DANCE_HALL_ROUTES.has(route):
		return _leave_dance_hall_route(route)
	if QUIT_ROUTES.has(route):
		return _leave_quit_route(route)
	if not route.begins_with(INTRO_PREFIX):
		return false
	var stage_number = int(route.trim_prefix(INTRO_PREFIX))
	var entry_stage = stage_number if stage_number >= RrkIntroStages.FIRST_TOUR_STAGE else RrkIntroStages.FIRST_STAGE
	if not _show(module.show_intro.bind(entry_stage)):
		return false
	var intro = module.flow.base_screen()
	if stage_number == RrkIntroStages.CAMPSITE_STAGE:
		return intro is RrkCampsiteScreen and _leave_campsite_quit()
	if not intro is RrkIntroScreen:
		return false
	if stage_number != entry_stage:
		intro.begin_stage(stage_number)
	if stage_number <= RrkIntroStages.LAST_SKIPPABLE_STAGE:
		return _leave_through_sign_in()
	module.handle_back()
	_step(2)
	if exited or not module.flow.base_screen() is RrkIntroScreen:
		return false
	module.leave_game()
	_step_until(func(): return exited)
	return exited

func _leave_through_sign_in() -> bool:
	module.handle_back()
	_step(3)
	if not module.flow.base_screen() is RrkSignInScreen:
		return false
	return _leave_from_sign_in()

func _leave_from_sign_in() -> bool:
	module.handle_back()
	_step(2)
	var quit_box = module.flow.top_screen()
	if not quit_box is RrkQuitScreen:
		return false
	module.leave_game()
	_step_until(func(): return exited)
	return exited

func _leave_sign_in_route(route: String) -> bool:
	var session = module.session
	session.create_profile(DIALOG_PROFILE)
	session.set_active_profile(DIALOG_PROFILE)
	if route == "sign_in_replay":
		for path in range(1, RrkAssets.PATH_COUNT + 1):
			session.set_counter(path, RrkProgress.SUPPLY_MAX)
			session.award_bonus(path)
	if not _show(module.replace_screen.bind("sign_in", 0)):
		return false
	_step(2)
	var sign_in = module.flow.base_screen()
	if not sign_in is RrkSignInScreen:
		return false
	if route == "sign_in_leave":
		return _leave_from_sign_in()
	if route == "sign_in_remove":
		sign_in.ask_to_remove()
	else:
		sign_in.start(false)
	_step(2)
	if not module.flow.top_screen() is RrkSignInDialogScreen:
		return false
	module.leave_game()
	_step_until(func(): return exited)
	return exited

func _leave_practice_route(route: String) -> bool:
	var session = module.session
	session.create_profile(DIALOG_PROFILE)
	session.set_active_profile(DIALOG_PROFILE)
	if not _show(module.replace_screen.bind("practice", 0)):
		return false
	_step(2)
	var practice = module.flow.base_screen()
	if not practice is RrkPracticeScreen:
		return false
	if route == "practice_leave":
		module.handle_back()
		_step(3)
		if not module.flow.base_screen() is RrkSignInScreen:
			return false
		return _leave_from_sign_in()
	practice.open_site(0)
	_step(3)
	var site = module.flow.base_screen()
	if not site is RrkPlaceholderScreen or site.screen_name != "skill_site":
		return false
	module.handle_back()
	_step(3)
	if not module.flow.base_screen() is RrkPracticeScreen:
		return false
	module.leave_game()
	_step_until(func(): return exited)
	return exited

func _leave_campsite_route(route: String) -> bool:
	var session = module.session
	session.create_profile(DIALOG_PROFILE)
	session.set_active_profile(DIALOG_PROFILE)
	var mode = 0
	if route == "campsite_walk_in":
		mode = 3
	elif route == "campsite_owl":
		mode = 9
	if not _show(module.replace_screen.bind("campsite", mode)):
		return false
	_step(2)
	var campsite = module.flow.base_screen()
	if not campsite is RrkCampsiteScreen:
		return false
	match route:
		"campsite_quit":
			return _leave_campsite_quit()
		"campsite_list":
			campsite.open_list()
			_step(2)
			if not module.flow.top_screen() is RrkSuppliesListScreen:
				return false
		"campsite_sign":
			campsite.press_sign(2)
		"campsite_radio":
			campsite.click_radio()
		_:
			if not campsite.locked:
				return false
	module.leave_game()
	_step_until(func(): return exited)
	return exited

func _leave_camp_route(route: String) -> bool:
	var session = module.session
	session.create_profile(DIALOG_PROFILE)
	session.set_active_profile(DIALOG_PROFILE)
	var base = "campsite" if route == "camp_supplies_list" else "skill_site"
	var path = 0 if route == "camp_supplies_list" else 2
	if route == "camp_owl_ride":
		if not _show(module.replace_screen.bind("owl_ride", 2)):
			return false
		_step(2)
		if not module.flow.base_screen() is RrkOwlRideScreen or not module.flow.base_screen().locked:
			return false
	else:
		if not _show(module.replace_screen.bind(base, path)):
			return false
		_step(2)
		module.show_screen("supplies_list" if route == "camp_supplies_list" else "level_set", path)
		_step(2)
		var top = module.flow.top_screen()
		if not (top is RrkSuppliesListScreen or top is RrkLevelSetScreen):
			return false
	module.leave_game()
	_step_until(func(): return exited)
	return exited

func _leave_pop_route(route: String) -> bool:
	var session = module.session
	session.create_profile(DIALOG_PROFILE)
	session.set_active_profile(DIALOG_PROFILE)
	if route.begins_with("progress"):
		return _leave_progress_route(route)
	if not _show(module.replace_screen.bind("campsite", 0)):
		return false
	_step(2)
	module.show_screen("pop")
	_step(3)
	var pop = module.flow.top_screen()
	if not pop is RrkPopScreen:
		return false
	if route == "pop_education":
		pop.pages.open_topics()
		pop.pages.open_book(0)
	elif route == "pop_pending":
		pop.begin_destination("menu")
	module.leave_game()
	_step_until(func(): return exited)
	return exited

func _leave_dance_hall_route(route: String) -> bool:
	var session = module.session
	session.create_profile(DIALOG_PROFILE)
	session.set_active_profile(DIALOG_PROFILE)
	if not _show(module.replace_screen.bind("dance_hall", 0)):
		return false
	_step(2)
	var hall = module.flow.base_screen()
	if not hall is RrkDanceHallScreen:
		return false
	if route == "dance_hall_song" and not hall.choose_song(0):
		return false
	module.leave_game()
	_step_until(func(): return exited)
	return exited

func _leave_progress_route(route: String) -> bool:
	if not _show(module.replace_screen.bind("progress", 0)):
		return false
	_step(2)
	var progress = module.flow.base_screen()
	if not progress is RrkProgressScreen:
		return false
	if route != "progress_hub":
		progress.open_site(1)
	if route == "progress_preview":
		progress.begin_print()
		if not progress.print_job.is_open():
			return false
	module.leave_game()
	_step_until(func(): return exited)
	return exited

func _leave_quit_route(route: String) -> bool:
	var session = module.session
	session.create_profile(DIALOG_PROFILE)
	session.set_active_profile(DIALOG_PROFILE)
	if not _show(module.replace_screen.bind("campsite", 0)):
		return false
	_step(2)
	if route == "quit_box_pop":
		module.show_screen("pop")
		_step(3)
		if not module.flow.top_screen() is RrkPopScreen:
			return false
		module.flow.top_screen().on_hotspot("stop")
		_step(3)
	else:
		module.handle_back()
		_step(2)
	var quit_box = module.flow.top_screen()
	if not quit_box is RrkQuitScreen:
		return false
	if route == "quit_box_no":
		quit_box.say_no()
		_step(3)
		if module.flow.top_screen() is RrkQuitScreen:
			return false
		module.leave_game()
	else:
		quit_box.say_yes()
	_step_until(func(): return exited)
	return exited

func _leave_campsite_quit() -> bool:
	module.handle_back()
	_step(2)
	var quit_box = module.flow.top_screen()
	if not quit_box is RrkQuitScreen:
		return false
	module.leave_game()
	_step_until(func(): return exited)
	return exited

func _show(request: Callable) -> bool:
	_go(request)
	return module.flow.base_screen() != null

func _module() -> TlcShellModule:
	return module
