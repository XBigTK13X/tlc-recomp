extends "res://testing/suites/shell_exit_routes.gd"

const OpeningRoute = preload("res://testing/suites/rrs_exit_route_opening.gd")
const SignInRoute = preload("res://testing/suites/rrs_exit_route_sign_in.gd")
const WorldRoute = preload("res://testing/suites/rrs_exit_route_world.gd")
const OverlayRoute = preload("res://testing/suites/rrs_exit_route_bezel_options_progress.gd")
const LeavingRoute = preload("res://testing/suites/rrs_exit_route_leaving_game.gd")
const SkillwayRoute = preload("res://testing/suites/rrs_exit_route_skillway.gd")
const MirrorRoute = preload("res://testing/suites/rrs_exit_route_mirror.gd")
const MirrorHallRoute = preload("res://testing/suites/rrs_exit_route_mirror_hall.gd")
const RunwayRoute = preload("res://testing/suites/rrs_exit_route_runway.gd")
const ScienceRoute = preload("res://testing/suites/rrs_exit_route_science.gd")
const JournalRoute = preload("res://testing/suites/rrs_exit_route_journal.gd")
const EmailRoute = preload("res://testing/suites/rrs_exit_route_email.gd")
const ClosingRoute = preload("res://testing/suites/rrs_exit_route_closing.gd")
const PlacesRoute = preload("res://testing/suites/rrs_exit_route_places.gd")
const PLACEHOLDER_ROUTES = ["placeholder_leave"]

var module: RrsModule

static func all_routes() -> Array:
	return PLACEHOLDER_ROUTES + OpeningRoute.ROUTES + SignInRoute.ROUTES + WorldRoute.ROUTES + OverlayRoute.ROUTES + LeavingRoute.ROUTES + SkillwayRoute.ROUTES + MirrorRoute.ROUTES + MirrorHallRoute.ROUTES + RunwayRoute.ROUTES + ScienceRoute.ROUTES + JournalRoute.ROUTES + EmailRoute.ROUTES + ClosingRoute.ROUTES + PlacesRoute.ROUTES

func leave(portal_host: Node, route: String) -> bool:
	module = portal_host.module
	_begin(portal_host)
	var reachers = [SignInRoute, WorldRoute, OverlayRoute, LeavingRoute, SkillwayRoute, MirrorRoute, MirrorHallRoute, RunwayRoute, ScienceRoute, JournalRoute, EmailRoute, ClosingRoute, PlacesRoute].filter(func(script): return route in script.ROUTES)
	if not reachers.is_empty():
		if not reachers[0].reach(module, clock, route):
			return false
		module.leave_game()
		_step_until(func(): return exited)
		return exited
	if route in OpeningRoute.ROUTES:
		if not OpeningRoute.reach(module, clock, route):
			return false
	else:
		module.flow.handle_input(EngineTestSupport.key_press(KEY_SPACE))
		_step()
		module.replace_screen("tower_room")
		_step()
		if not module.flow.base_screen() is RrsPlaceholderScreen:
			return false
	module.flow.handle_input(EngineTestSupport.key_press(KEY_ESCAPE))
	_step()
	if module.flow.top_screen() is RrsQuitQuestion:
		module.flow.handle_input(EngineTestSupport.key_press(KEY_Y))
	_step_until(func(): return exited)
	return exited

func _module() -> TlcShellModule:
	return module
