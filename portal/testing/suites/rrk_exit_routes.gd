extends "res://testing/suites/shell_exit_routes.gd"

const ActionReactionRoutes = preload("res://testing/suites/rrk_exit_route_action_reaction.gd")
const CampClockRoutes = preload("res://testing/suites/rrk_exit_route_camp_clock.gd")
const CanoeMatchRoutes = preload("res://testing/suites/rrk_exit_route_canoe_match.gd")
const CountingLakeRoutes = preload("res://testing/suites/rrk_exit_route_counting_lake.gd")
const StairGateRoutes = preload("res://testing/suites/rrk_exit_route_stair_gate.gd")
const DinerEntranceRoutes = preload("res://testing/suites/rrk_exit_route_diner_entrance.gd")
const LumberEntranceRoutes = preload("res://testing/suites/rrk_exit_route_lumber_entrance.gd")
const PaintEntranceRoutes = preload("res://testing/suites/rrk_exit_route_paint_entrance.gd")
const LakeEntranceRoutes = preload("res://testing/suites/rrk_exit_route_lake_entrance.gd")
const DinerLineupRoutes = preload("res://testing/suites/rrk_exit_route_diner_lineup.gd")
const NumberLumberRoutes = preload("res://testing/suites/rrk_exit_route_number_lumber.gd")
const BridgeRoutes = preload("res://testing/suites/rrk_exit_route_bridge.gd")
const LadderRoutes = preload("res://testing/suites/rrk_exit_route_ladder.gd")
const TurtleRoutes = preload("res://testing/suites/rrk_exit_route_turtle.gd")
const ScrapbookRoutes = preload("res://testing/suites/rrk_exit_route_seasons_scrapbook.gd")
const PaintingRoutes = preload("res://testing/suites/rrk_exit_route_playful_painting.gd")
const LibraryRoutes = preload("res://testing/suites/rrk_exit_route_camp_library.gd")
const BearingsRoutes = preload("res://testing/suites/rrk_exit_route_get_your_bearings.gd")
const ClosingRoutes = preload("res://testing/suites/rrk_exit_route_closing.gd")
const INTRO_PREFIX = "intro_stage_"
const INTRO_STAGE_COUNT = 13
const SIGN_IN_ROUTES = ["sign_in_leave", "sign_in_remove", "sign_in_replay"]
const PRACTICE_ROUTES = ["practice_leave", "practice_site"]
const CAMPSITE_ROUTES = ["campsite_quit", "campsite_list", "campsite_walk_in", "campsite_owl", "campsite_sign", "campsite_radio"]
const CAMP_ROUTES = ["camp_supplies_list", "camp_level_set", "camp_owl_ride"]
const POP_ROUTES = ["pop_pad", "pop_education", "pop_pending", "progress_hub", "progress_report", "progress_preview"]
const DANCE_HALL_ROUTES = ["dance_hall_idle", "dance_hall_song"]
const QUIT_ROUTES = ["quit_box_yes", "quit_box_no", "quit_box_pop"]
const GATEWAY_ROUTES = ["trail_walk", "gateway_enter", "gateway_first_lines", "gateway_wrong", "gateway_solve", "gateway_back", "gateway_forward"]
const ENTRANCE_ROUTES = ["entrance_enter", "entrance_conversation", "entrance_cut", "entrance_mattie", "entrance_west", "entrance_site"]
const GATEWAY_FRAME_MILLISECONDS = 125
const GATEWAY_FRAME_LIMIT = 600
const ENTRANCE_FRAME_LIMIT = 600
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
	routes.append_array(GATEWAY_ROUTES)
	routes.append_array(ENTRANCE_ROUTES)
	routes.append_array(DinerEntranceRoutes.ROUTES)
	routes.append_array(LumberEntranceRoutes.ROUTES)
	routes.append_array(PaintEntranceRoutes.ROUTES)
	routes.append_array(LakeEntranceRoutes.ROUTES)
	routes.append_array(CampClockRoutes.ROUTES)
	routes.append_array(ActionReactionRoutes.ROUTES)
	routes.append_array(CanoeMatchRoutes.ROUTES)
	routes.append_array(CountingLakeRoutes.ROUTES)
	routes.append_array(DinerLineupRoutes.ROUTES)
	routes.append_array(NumberLumberRoutes.ROUTES)
	routes.append_array(StairGateRoutes.ROUTES)
	routes.append_array(BridgeRoutes.ROUTES)
	routes.append_array(LadderRoutes.ROUTES)
	routes.append_array(TurtleRoutes.ROUTES)
	routes.append_array(ScrapbookRoutes.ROUTES)
	routes.append_array(PaintingRoutes.ROUTES)
	routes.append_array(LibraryRoutes.ROUTES)
	routes.append_array(BearingsRoutes.ROUTES)
	routes.append_array(ClosingRoutes.ROUTES)
	return routes

static func route_for_cycle(cycle_index: int) -> String:
	var routes = all_routes()
	return routes[cycle_index % routes.size()]

func leave(portal_host: Node, route: String) -> bool:
	module = portal_host.module
	_begin(portal_host)
	_reset_profile()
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
	if GATEWAY_ROUTES.has(route):
		return _leave_gateway_route(route)
	if ENTRANCE_ROUTES.has(route):
		return _leave_entrance_route(route)
	if DinerEntranceRoutes.ROUTES.has(route):
		return _leave_diner_entrance_route(route)
	if LumberEntranceRoutes.ROUTES.has(route):
		return _leave_lumber_entrance_route(route)
	if PaintEntranceRoutes.ROUTES.has(route):
		return _leave_paint_entrance_route(route)
	if LakeEntranceRoutes.ROUTES.has(route):
		return _leave_lake_entrance_route(route)
	if ActionReactionRoutes.ROUTES.has(route):
		return _leave_action_reaction_route(route)
	if CampClockRoutes.ROUTES.has(route):
		return _leave_camp_clock_route(route)
	if CanoeMatchRoutes.ROUTES.has(route):
		return _leave_canoe_match_route(route)
	if CountingLakeRoutes.ROUTES.has(route):
		return _leave_counting_lake_route(route)
	if DinerLineupRoutes.ROUTES.has(route):
		return _leave_diner_lineup_route(route)
	if NumberLumberRoutes.ROUTES.has(route):
		return _leave_number_lumber_route(route)
	if StairGateRoutes.ROUTES.has(route):
		return _leave_stair_gate_route(route)
	if BridgeRoutes.ROUTES.has(route):
		return _leave_bridge_route(route)
	if LadderRoutes.ROUTES.has(route):
		return _leave_ladder_route(route)
	if TurtleRoutes.ROUTES.has(route):
		return _leave_turtle_route(route)
	if ScrapbookRoutes.ROUTES.has(route):
		return _leave_scrapbook_route(route)
	if LibraryRoutes.ROUTES.has(route):
		return _leave_library_route(route)
	if BearingsRoutes.ROUTES.has(route):
		return _leave_bearings_route(route)
	if ClosingRoutes.ROUTES.has(route):
		return _leave_closing_route(route)
	if PaintingRoutes.ROUTES.has(route):
		return _leave_painting_route(route)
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

func _reset_profile() -> void:
	if module.session.has_profile(DIALOG_PROFILE):
		module.session.delete_profile(DIALOG_PROFILE)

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
	if not site is RrkCountingLakeScreen or not CountingLakeRoutes.finish(site, module.host.sound_pool):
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

func _leave_gateway_route(route: String) -> bool:
	var session = module.session
	session.create_profile(DIALOG_PROFILE)
	session.set_active_profile(DIALOG_PROFILE)
	if route != "gateway_first_lines" and route != "gateway_enter":
		session.mark_visited(0)
	if not _show(module.replace_screen.bind("trail" if route == "trail_walk" else "gateway", 1)):
		return false
	_step(2)
	if route == "trail_walk":
		if not module.flow.base_screen() is RrkTrailScreen:
			return false
	else:
		var gateway = module.flow.base_screen()
		if not gateway is RrkGatewayScreen or not _reach_gateway_state(gateway, route):
			return false
	module.leave_game()
	_step_until(func(): return exited)
	return exited

func _reach_gateway_state(gateway: RrkGatewayScreen, route: String) -> bool:
	if route == "gateway_enter":
		return gateway.locked
	if route == "gateway_first_lines":
		return _play_gateway(gateway, func(): return gateway.cast.handle != TlcSoundPool.NO_HANDLE)
	if not _play_gateway(gateway, func(): return not gateway.locked and not gateway.cast.is_anyone_playing()):
		return false
	var rules = gateway.puzzle.rules
	if route == "gateway_back":
		gateway.handle_back()
		return gateway.leaving
	if route == "gateway_wrong":
		gateway.on_hotspot(RrkKeyGate.key_spot((rules.target + 1) % rules.key_count))
		return not gateway.puzzle.keys_enabled
	gateway.on_hotspot(RrkKeyGate.key_spot(rules.target))
	if route == "gateway_solve":
		return gateway.puzzle.is_solved
	if not _play_gateway(gateway, func(): return gateway.puzzle.gate_line_done):
		return false
	gateway.on_hotspot(RrkGatewayScreen.FORWARD_SPOT)
	return gateway.leaving

func _play_gateway(gateway: RrkGatewayScreen, condition: Callable) -> bool:
	for ii in GATEWAY_FRAME_LIMIT:
		if condition.call():
			return true
		gateway.advance_animation(GATEWAY_FRAME_MILLISECONDS)
		if not condition.call() and gateway.cast.handle != TlcSoundPool.NO_HANDLE:
			module.host.sound_pool.stop(gateway.cast.handle)
	return condition.call()

func _leave_entrance_route(route: String) -> bool:
	var session = module.session
	session.create_profile(DIALOG_PROFILE)
	session.set_active_profile(DIALOG_PROFILE)
	if not route in ["entrance_enter", "entrance_conversation", "entrance_cut"]:
		session.mark_visited(1)
	if not _show(module.replace_screen.bind("entrance", 1)):
		return false
	_step(2)
	var entrance = module.flow.base_screen()
	if not entrance is RrkEntranceScreen or not _reach_entrance_state(entrance, route):
		return false
	module.leave_game()
	_step_until(func(): return exited)
	return exited

func _reach_entrance_state(entrance: RrkEntranceScreen, route: String) -> bool:
	var scene: RrkCampEntrance = entrance.scene
	if route == "entrance_enter":
		return entrance.locked
	if route == "entrance_conversation":
		return _play_entrance(entrance, func(): return scene.matties[1].playing)
	if route == "entrance_cut":
		return _play_entrance(entrance, func(): return entrance.cursor_hidden)
	if not _play_entrance(entrance, func(): return not entrance.locked):
		return false
	if route == "entrance_mattie":
		scene.click_mattie()
		return scene.near_talker.active
	entrance.on_hotspot(RrkEntranceScreen.CAMPSITE_SPOT if route == "entrance_west" else RrkEntranceScreen.SITE_SPOT)
	return entrance.leaving

func _play_entrance(entrance: RrkEntranceScreen, condition: Callable) -> bool:
	for ii in ENTRANCE_FRAME_LIMIT:
		if condition.call():
			return true
		entrance.advance_animation(GATEWAY_FRAME_MILLISECONDS)
	return condition.call()

func _leave_diner_entrance_route(route: String) -> bool:
	var session = module.session
	session.create_profile(DIALOG_PROFILE)
	session.set_active_profile(DIALOG_PROFILE)
	DinerEntranceRoutes.prepare(session, route)
	if not _show(module.replace_screen.bind("entrance", 2)):
		return false
	_step(2)
	var entrance = module.flow.base_screen()
	if not entrance is RrkEntranceScreen or not DinerEntranceRoutes.reach(entrance, module.host.sound_pool, route):
		return false
	module.leave_game()
	_step_until(func(): return exited)
	return exited

func _leave_lumber_entrance_route(route: String) -> bool:
	var session = module.session
	session.create_profile(DIALOG_PROFILE)
	session.set_active_profile(DIALOG_PROFILE)
	LumberEntranceRoutes.prepare(session, route)
	if not _show(LumberEntranceRoutes.open(module, route)):
		return false
	_step(2)
	var entrance = module.flow.base_screen()
	if not entrance is RrkEntranceScreen or not LumberEntranceRoutes.reach(entrance, module.host.sound_pool, route):
		return false
	module.leave_game()
	_step_until(func(): return exited)
	return exited

func _leave_paint_entrance_route(route: String) -> bool:
	var session = module.session
	session.create_profile(DIALOG_PROFILE)
	session.set_active_profile(DIALOG_PROFILE)
	PaintEntranceRoutes.prepare(session, route)
	if not _show(PaintEntranceRoutes.open(module, route)):
		return false
	_step(2)
	var entrance = module.flow.base_screen()
	if not entrance is RrkEntranceScreen or not PaintEntranceRoutes.reach(entrance, module.host.sound_pool, route):
		return false
	module.leave_game()
	_step_until(func(): return exited)
	return exited

func _leave_lake_entrance_route(route: String) -> bool:
	var session = module.session
	session.create_profile(DIALOG_PROFILE)
	session.set_active_profile(DIALOG_PROFILE)
	LakeEntranceRoutes.prepare(session, route)
	if not _show(LakeEntranceRoutes.open(module, route)):
		return false
	_step(2)
	var entrance = module.flow.base_screen()
	if not entrance is RrkEntranceScreen or not LakeEntranceRoutes.reach(entrance, module.host.sound_pool, route):
		return false
	module.leave_game()
	_step_until(func(): return exited)
	return exited

func _leave_action_reaction_route(route: String) -> bool:
	var session = module.session
	session.create_profile(DIALOG_PROFILE)
	session.set_active_profile(DIALOG_PROFILE)
	if route != "reaction_instructions":
		session.mark_scene_e_intro_played(2)
	if not _show(module.replace_screen.bind("play_and_learn", 2)):
		return false
	_step(2)
	var screen = module.flow.base_screen()
	if not screen is RrkActionReactionScreen or not ActionReactionRoutes.reach(screen, module.host.sound_pool, route):
		return false
	module.leave_game()
	_step_until(func(): return exited)
	return exited

func _leave_scrapbook_route(route: String) -> bool:
	var session = module.session
	session.create_profile(DIALOG_PROFILE)
	session.set_active_profile(DIALOG_PROFILE)
	if route != "scrapbook_intro":
		session.mark_scene_e_intro_played(3)
	if not _show(module.replace_screen.bind("play_and_learn", 3)):
		return false
	_step(2)
	var screen = module.flow.base_screen()
	if not screen is RrkSeasonsScrapbookScreen or not ScrapbookRoutes.reach(screen, route):
		return false
	module.leave_game()
	_step_until(func(): return exited)
	return exited

func _leave_library_route(route: String) -> bool:
	var session = module.session
	session.create_profile(DIALOG_PROFILE)
	session.set_active_profile(DIALOG_PROFILE)
	session.set_printing_enabled(true)
	session.set_library_book(0, LibraryRoutes.STORY)
	if route != LibraryRoutes.INTRO_ROUTE:
		session.mark_scene_e_intro_played(5)
	if not _show(module.replace_screen.bind("play_and_learn", 5)):
		return false
	_step(2)
	var screen = module.flow.base_screen()
	if not screen is RrkCampLibraryScreen or not LibraryRoutes.reach(screen, module.host.sound_pool, route):
		return false
	module.leave_game()
	_step_until(func(): return exited)
	return exited

func _leave_bearings_route(route: String) -> bool:
	var session = module.session
	session.create_profile(DIALOG_PROFILE)
	session.set_active_profile(DIALOG_PROFILE)
	if not _show(module.replace_screen.bind("skill_site", 4)):
		return false
	_step(2)
	var screen = module.flow.base_screen()
	if not screen is RrkGetYourBearingsScreen or not BearingsRoutes.reach(screen, module.host.sound_pool, route):
		return false
	if [BearingsRoutes.LIST_ROUTE, BearingsRoutes.POP_ROUTE, BearingsRoutes.RIDE_ROUTE].has(route):
		_step(2)
		if module.flow.top_screen() == screen:
			return false
	module.leave_game()
	_step_until(func(): return exited)
	return exited

func _leave_painting_route(route: String) -> bool:
	var session = module.session
	session.create_profile(DIALOG_PROFILE)
	session.set_active_profile(DIALOG_PROFILE)
	if route != "paint_intro":
		session.mark_scene_e_intro_played(4)
	if not _show(module.replace_screen.bind("play_and_learn", 4)):
		return false
	_step(2)
	var screen = module.flow.base_screen()
	if not screen is RrkPlayfulPaintingScreen or not PaintingRoutes.reach(screen, route):
		return false
	module.leave_game()
	_step_until(func(): return exited)
	return exited

func _leave_camp_clock_route(route: String) -> bool:
	var session = module.session
	session.create_profile(DIALOG_PROFILE)
	session.set_active_profile(DIALOG_PROFILE)
	if route != "clock_instructions":
		session.mark_scene_e_intro_played(1)
	if not _show(module.replace_screen.bind("play_and_learn", 1)):
		return false
	_step(2)
	var screen = module.flow.base_screen()
	if not screen is RrkCampClockScreen or not CampClockRoutes.reach(screen, module.host.sound_pool, route):
		return false
	module.leave_game()
	_step_until(func(): return exited)
	return exited

func _leave_canoe_match_route(route: String) -> bool:
	var session = module.session
	session.create_profile(DIALOG_PROFILE)
	session.set_active_profile(DIALOG_PROFILE)
	CanoeMatchRoutes.prepare(session, route)
	if not _show(module.replace_screen.bind("skill_site", 1)):
		return false
	_step(2)
	var screen = module.flow.base_screen()
	if not screen is RrkCanoeMatchScreen or not CanoeMatchRoutes.reach(screen, module.host.sound_pool, route):
		return false
	if route == CanoeMatchRoutes.POP_ROUTE:
		_step(2)
		if not module.flow.top_screen() is RrkPopScreen:
			return false
	module.leave_game()
	_step_until(func(): return exited)
	return exited

func _leave_counting_lake_route(route: String) -> bool:
	var session = module.session
	session.create_profile(DIALOG_PROFILE)
	session.set_active_profile(DIALOG_PROFILE)
	CountingLakeRoutes.prepare(session, route)
	if not _show(module.replace_screen.bind("skill_site", CountingLakeRoutes.PATH)):
		return false
	_step(2)
	var screen = module.flow.base_screen()
	if not screen is RrkCountingLakeScreen or not CountingLakeRoutes.reach(screen, module.host.sound_pool, route):
		return false
	if CountingLakeRoutes.OVERLAY_ROUTES.has(route) or route == "counting_ride":
		_step(3)
		var expected = module.current_route.name == "owl_ride" if route == "counting_ride" else module.flow.top_screen() != screen
		if not expected:
			return false
	module.leave_game()
	_step_until(func(): return exited)
	return exited

func _leave_diner_lineup_route(route: String) -> bool:
	var session = module.session
	session.create_profile(DIALOG_PROFILE)
	session.set_active_profile(DIALOG_PROFILE)
	if not _show(module.replace_screen.bind("skill_site", 2)):
		return false
	_step(2)
	var screen = module.flow.base_screen()
	if not screen is RrkDinerLineupScreen or not DinerLineupRoutes.reach(screen, module.host.sound_pool, route):
		return false
	if route == DinerLineupRoutes.POP_ROUTE:
		_step(2)
		if not module.flow.top_screen() is RrkPopScreen:
			return false
	if route in ["diner_cut", "diner_ride"]:
		_step(2)
		var expected = "site_cut" if route == "diner_cut" else "owl_ride"
		if module.current_route.name != expected:
			return false
	module.leave_game()
	_step_until(func(): return exited)
	return exited

func _leave_number_lumber_route(route: String) -> bool:
	var session = module.session
	session.create_profile(DIALOG_PROFILE)
	session.set_active_profile(DIALOG_PROFILE)
	if not _show(module.replace_screen.bind("skill_site", 3)):
		return false
	_step(2)
	var screen = module.flow.base_screen()
	if not screen is RrkNumberLumberScreen or not NumberLumberRoutes.reach(screen, module.host.sound_pool, route):
		return false
	if route == "lumber_board_owl_ride":
		_step(2)
		if not module.flow.base_screen() is RrkOwlRideScreen:
			return false
	if route == NumberLumberRoutes.POP_ROUTE:
		_step(2)
		if not module.flow.top_screen() is RrkPopScreen:
			return false
	module.leave_game()
	_step_until(func(): return exited)
	return exited

func _leave_stair_gate_route(route: String) -> bool:
	var session = module.session
	session.create_profile(DIALOG_PROFILE)
	session.set_active_profile(DIALOG_PROFILE)
	StairGateRoutes.prepare(session, route)
	var on_trail = route == StairGateRoutes.TRAIL_ROUTE
	if not _show(module.replace_screen.bind("trail" if on_trail else "gateway", 2)):
		return false
	_step(2)
	var screen = module.flow.base_screen()
	if on_trail:
		if not screen is RrkTrailScreen:
			return false
	elif not screen is RrkGatewayScreen or not StairGateRoutes.reach(screen, module.host.sound_pool, route):
		return false
	module.leave_game()
	_step_until(func(): return exited)
	return exited

func _leave_bridge_route(route: String) -> bool:
	var session = module.session
	session.create_profile(DIALOG_PROFILE)
	session.set_active_profile(DIALOG_PROFILE)
	BridgeRoutes.prepare(session, route)
	var on_trail = route == BridgeRoutes.TRAIL_ROUTE
	if not _show(module.replace_screen.bind("trail" if on_trail else "gateway", 3)):
		return false
	_step(2)
	var screen = module.flow.base_screen()
	if on_trail:
		if not screen is RrkTrailScreen:
			return false
	elif not screen is RrkGatewayScreen or not BridgeRoutes.reach(screen, module.host.sound_pool, route):
		return false
	module.leave_game()
	_step_until(func(): return exited)
	return exited

func _leave_ladder_route(route: String) -> bool:
	var session = module.session
	session.create_profile(DIALOG_PROFILE)
	session.set_active_profile(DIALOG_PROFILE)
	LadderRoutes.prepare(session, route)
	var on_trail = route == LadderRoutes.TRAIL_ROUTE
	if not _show(module.replace_screen.bind("trail" if on_trail else "gateway", 4)):
		return false
	_step(2)
	var screen = module.flow.base_screen()
	if on_trail:
		if not screen is RrkTrailScreen:
			return false
	elif not screen is RrkGatewayScreen or not LadderRoutes.reach(screen, module.host.sound_pool, route):
		return false
	module.leave_game()
	_step_until(func(): return exited)
	return exited

func _leave_turtle_route(route: String) -> bool:
	var session = module.session
	session.create_profile(DIALOG_PROFILE)
	session.set_active_profile(DIALOG_PROFILE)
	TurtleRoutes.prepare(session, route)
	var on_trail = route == TurtleRoutes.TRAIL_ROUTE
	if not _show(module.replace_screen.bind("trail" if on_trail else "gateway", 5)):
		return false
	_step(2)
	var screen = module.flow.base_screen()
	if on_trail:
		if not screen is RrkTrailScreen:
			return false
	elif not screen is RrkGatewayScreen or not TurtleRoutes.reach(screen, module.host.sound_pool, route):
		return false
	module.leave_game()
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

func _leave_closing_route(route: String) -> bool:
	var session = module.session
	session.create_profile(DIALOG_PROFILE)
	session.set_active_profile(DIALOG_PROFILE)
	if not _show(module.replace_screen.bind("closing", 0)):
		return false
	_step(2)
	var screen = module.flow.base_screen()
	if not screen is RrkClosingScreen or not ClosingRoutes.reach(screen, module.host.sound_pool, route):
		return false
	module.leave_game()
	_step_until(func(): return exited)
	return exited
