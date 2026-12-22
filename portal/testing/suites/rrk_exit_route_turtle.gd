extends RefCounted

const StairRoutes = preload("res://testing/suites/rrk_exit_route_stair_gate.gd")
const ROUTES = ["turtle_trail", "turtle_enter", "turtle_wrong", "turtle_solve", "turtle_back", "turtle_ride"]
const TRAIL_ROUTE = "turtle_trail"

static func prepare(session: RrkSession, _route: String) -> void:
	session.mark_visited(RrkAssets.P5_GATEWAY_VISITED_INDEX)

static func reach(gateway: RrkGatewayScreen, pool: TlcSoundPool, route: String) -> bool:
	if route == "turtle_enter":
		return gateway.locked
	if not StairRoutes.play(gateway, pool, func(): return not gateway.locked and not gateway.cast.is_anyone_playing()):
		return false
	if route == "turtle_back":
		gateway.handle_back()
		return gateway.leaving
	var correct: int = gateway.puzzle.rules.correct_slot
	if route == "turtle_wrong":
		gateway.on_hotspot(RrkTurtleGate.turtle_spot((correct + 1) % RrkTurtleGateRules.SLOT_COUNT))
		return StairRoutes.play(gateway, pool, func(): return gateway.cast.handle != TlcSoundPool.NO_HANDLE)
	gateway.on_hotspot(RrkTurtleGate.turtle_spot(correct))
	if route == "turtle_solve":
		return gateway.locked and gateway.puzzle.is_solved
	if not StairRoutes.play(gateway, pool, func(): return gateway.puzzle.has_arrived):
		return false
	gateway.on_hotspot(RrkTurtleGate.CORRECT_SPOT)
	return StairRoutes.play(gateway, pool, func(): return gateway.puzzle.turtle_ride.playing)
