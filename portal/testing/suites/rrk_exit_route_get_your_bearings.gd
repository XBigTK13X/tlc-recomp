extends RefCounted

const ROUTES = ["bearings_board_line", "bearings_board_clue", "bearings_board_searching", "bearings_board_narrow", "bearings_board_found", "bearings_board_list", "bearings_board_pop", "bearings_board_demo", "bearings_board_award", "bearings_board_cut", "bearings_board_owl", "bearings_board_ride"]
const LIST_ROUTE = "bearings_board_list"
const POP_ROUTE = "bearings_board_pop"
const RIDE_ROUTE = "bearings_board_ride"
const FRAME_MILLISECONDS = 125
const FRAME_LIMIT = 900

static func reach(screen: RrkGetYourBearingsScreen, pool: TlcSoundPool, route: String) -> bool:
	if route == "bearings_board_line":
		return screen.locked and screen.talker.active
	if route == "bearings_board_clue":
		return play(screen, pool, func(): return screen.talker.current.get("player") == screen.baby and screen.talker.current.clip.begins_with(RrkAssets.GET_YOUR_BEARINGS_CLUE_SOUND_PREFIX) and screen.talker.current.gesture != "")
	if not play(screen, pool, func(): return not screen.locked):
		return false
	match route:
		"bearings_board_demo":
			screen.session().set_counter(4, 3)
			screen.new_round([], true)
			return play(screen, pool, func(): return screen.demo.step > 1)
		"bearings_board_award", "bearings_board_cut":
			if route == "bearings_board_cut":
				screen.session().set_counter(4, 6)
			screen.reward.finds = 1
			screen.choose(screen.current_round.hiding)
			if route == "bearings_board_cut":
				return play(screen, pool, func(): return screen.reward.cut.active)
			return screen.talker.active
		"bearings_board_owl", RIDE_ROUTE:
			screen.reward.offer()
			if not play(screen, pool, func(): return screen.reward.offering):
				return false
			if route == RIDE_ROUTE:
				screen.reward.accept()
		LIST_ROUTE:
			screen.open_list()
		POP_ROUTE:
			screen.open_pop()
		"bearings_board_narrow":
			screen.choose(wrong_cell(screen))
			return screen.locked
		"bearings_board_found":
			screen.choose(screen.current_round.hiding)
			return screen.found
	return true

static func wrong_cell(screen: RrkGetYourBearingsScreen) -> Vector2i:
	var landmarks = RrkGetYourBearingsRules.landmarks(screen.current_round.level).values()
	for cell in screen.board.tiles:
		if cell != screen.current_round.hiding and not landmarks.has(cell) and not screen.current_round.dead.has(cell):
			return cell
	return Vector2i.ZERO

static func play(screen: RrkGetYourBearingsScreen, pool: TlcSoundPool, condition: Callable) -> bool:
	for ii in FRAME_LIMIT:
		if condition.call():
			return true
		screen.advance_animation(FRAME_MILLISECONDS)
		if condition.call():
			return true
		if screen.talker.handle != TlcSoundPool.NO_HANDLE:
			pool.stop(screen.talker.handle)
		if screen.reward.owl_handle != TlcSoundPool.NO_HANDLE:
			pool.stop(screen.reward.owl_handle)
	return condition.call()
