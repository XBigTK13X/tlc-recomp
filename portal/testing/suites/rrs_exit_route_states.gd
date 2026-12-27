extends RefCounted

const SignInRoute = preload("res://testing/suites/rrs_exit_route_sign_in.gd")
const WorldRoute = preload("res://testing/suites/rrs_exit_route_world.gd")
const SkillwayRoute = preload("res://testing/suites/rrs_exit_route_skillway.gd")
const EmailRoute = preload("res://testing/suites/rrs_exit_route_email.gd")
const JournalRoute = preload("res://testing/suites/rrs_exit_route_journal.gd")
const RunwayRoute = preload("res://testing/suites/rrs_exit_route_runway.gd")
const ClosingRoute = preload("res://testing/suites/rrs_exit_route_closing.gd")
const REACHERS = [SignInRoute, WorldRoute, SkillwayRoute, EmailRoute, JournalRoute, RunwayRoute, ClosingRoute]
const STATES = ["sign_in_pending", "world_sam_line", "skillway_moving", "email_piece_in_hand", "journal_selected", "runway_jumping", "closing_mid_movie"]

static func prepare_state(portal_host: Node, state: String) -> bool:
	for reacher in REACHERS:
		if state in reacher.ROUTES:
			return reacher.reach(portal_host.module, portal_host.game_host.clock, state)
	return false
