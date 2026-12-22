extends RefCounted

const StairRoutes = preload("res://testing/suites/rrk_exit_route_stair_gate.gd")
const ROUTES = ["ladder_trail", "ladder_enter", "ladder_first_lines", "ladder_wrong", "ladder_solve", "ladder_back", "ladder_forward"]
const TRAIL_ROUTE = "ladder_trail"

static func prepare(session: RrkSession, route: String) -> void:
	if route != "ladder_first_lines" and route != "ladder_enter":
		session.mark_visited(RrkLadderGate.VISITED_INDEX)

static func reach(gateway: RrkGatewayScreen, pool: TlcSoundPool, route: String) -> bool:
	if route == "ladder_enter":
		return gateway.locked
	if route == "ladder_first_lines":
		return StairRoutes.play(gateway, pool, func(): return gateway.cast.handle != TlcSoundPool.NO_HANDLE) and gateway.locked
	if not StairRoutes.play(gateway, pool, func(): return not gateway.locked and not gateway.cast.is_anyone_playing()):
		return false
	if route == "ladder_back":
		gateway.handle_back()
		return gateway.leaving
	var rules = gateway.puzzle.rules
	rules.height = 0 if route == "ladder_wrong" else 1
	rules.position = RrkLadderGateRules.TARGET_POSITION
	gateway.on_hotspot(RrkLadderGate.arrow_spot(RrkLadderGateRules.Move.UP))
	if route == "ladder_wrong":
		return gateway.locked and not gateway.puzzle.is_solved
	if route == "ladder_solve":
		return gateway.locked and gateway.puzzle.is_solved
	if not StairRoutes.play(gateway, pool, func(): return not gateway.locked and gateway.hotspots.has_spot(RrkGatewayScreen.FORWARD_SPOT)):
		return false
	gateway.on_hotspot(RrkGatewayScreen.FORWARD_SPOT)
	return gateway.leaving
