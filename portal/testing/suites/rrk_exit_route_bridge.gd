extends RefCounted

const StairRoutes = preload("res://testing/suites/rrk_exit_route_stair_gate.gd")
const ROUTES = ["bridge_trail", "bridge_enter", "bridge_first_lines", "bridge_wrong", "bridge_solve", "bridge_back", "bridge_forward"]
const TRAIL_ROUTE = "bridge_trail"

static func prepare(session: RrkSession, route: String) -> void:
	if route != "bridge_first_lines" and route != "bridge_enter":
		session.mark_visited(RrkBridgeGate.VISITED_INDEX)

static func reach(gateway: RrkGatewayScreen, pool: TlcSoundPool, route: String) -> bool:
	if route == "bridge_enter":
		return gateway.locked
	if route == "bridge_first_lines":
		return StairRoutes.play(gateway, pool, func(): return gateway.cast.handle != TlcSoundPool.NO_HANDLE) and gateway.locked
	if not StairRoutes.play(gateway, pool, func(): return not gateway.locked and not gateway.cast.is_anyone_playing()):
		return false
	var rules = gateway.puzzle.rules
	if route == "bridge_back":
		gateway.handle_back()
		return gateway.leaving
	if route == "bridge_wrong":
		gateway.on_hotspot(RrkBridgeGate.choice_spot((rules.correct_slot + 1) % RrkBridgeGateRules.SLOT_COUNT))
		return gateway.locked and gateway.puzzle.picked_slot >= 0
	gateway.on_hotspot(RrkBridgeGate.choice_spot(rules.correct_slot))
	if route == "bridge_solve":
		return gateway.locked and gateway.puzzle.is_solved
	if not StairRoutes.play(gateway, pool, func(): return gateway.puzzle.is_crossable):
		return false
	gateway.on_hotspot(RrkGatewayScreen.FORWARD_SPOT)
	return gateway.leaving
