extends RefCounted

const ROUTES = ["stair_trail", "stair_enter", "stair_first_lines", "stair_wrong", "stair_solve", "stair_back", "stair_forward"]
const TRAIL_ROUTE = "stair_trail"
const FRAME_MILLISECONDS = 125
const FRAME_LIMIT = 600

static func prepare(session: RrkSession, route: String) -> void:
	if route != "stair_first_lines" and route != "stair_enter":
		session.mark_visited(3)

static func reach(gateway: RrkGatewayScreen, pool: TlcSoundPool, route: String) -> bool:
	if route == "stair_enter":
		return gateway.locked
	if route == "stair_first_lines":
		return play(gateway, pool, func(): return gateway.cast.handle != TlcSoundPool.NO_HANDLE) and gateway.locked
	if not play(gateway, pool, func(): return not gateway.locked and not gateway.cast.is_anyone_playing()):
		return false
	var rules = gateway.puzzle.rules
	if route == "stair_back":
		gateway.handle_back()
		return gateway.leaving
	if route == "stair_wrong":
		gateway.on_hotspot(RrkStairGate.choice_spot((rules.target + 1) % rules.choices.size()))
		return gateway.locked and gateway.puzzle.preview.visible
	gateway.on_hotspot(RrkStairGate.choice_spot(rules.target))
	if route == "stair_solve":
		return gateway.locked and gateway.puzzle.is_solved
	if not play(gateway, pool, func(): return not gateway.locked):
		return false
	gateway.on_hotspot(RrkGatewayScreen.FORWARD_SPOT)
	return gateway.leaving

static func play(gateway: RrkGatewayScreen, pool: TlcSoundPool, condition: Callable) -> bool:
	for ii in FRAME_LIMIT:
		if condition.call():
			return true
		gateway.advance_animation(FRAME_MILLISECONDS)
		if not condition.call() and gateway.cast.handle != TlcSoundPool.NO_HANDLE:
			pool.stop(gateway.cast.handle)
	return condition.call()
