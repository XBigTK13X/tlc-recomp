extends RefCounted

const ROUTES = ["lumber_board_arrival", "lumber_board_line", "lumber_board_jump", "lumber_board_transfer", "lumber_board_crossing", "lumber_board_award", "lumber_board_cutscene", "lumber_board_offer", "lumber_board_owl_ride", "lumber_board_pop"]
const POP_ROUTE = "lumber_board_pop"
const FRAME_MILLISECONDS = 125
const FRAME_LIMIT = 900

static func reach(screen: RrkNumberLumberScreen, pool: TlcSoundPool, route: String) -> bool:
	if route == "lumber_board_arrival":
		return screen.locked and screen.talking_babs.active
	if not play(screen, pool, func(): return not screen.locked):
		return false
	match route:
		"lumber_board_award", "lumber_board_offer", "lumber_board_owl_ride", "lumber_board_cutscene":
			return reach_reward(screen, pool, route)
		POP_ROUTE:
			screen.open_pop()
			return true
		"lumber_board_line":
			screen.click_mattie()
			return screen.mattie.active
		"lumber_board_jump":
			screen.choose(3)
			return play(screen, pool, func(): return screen.babs.position > 0)
		"lumber_board_transfer":
			screen.lay(board_of([2], [], []))
			play(screen, pool, func(): return not screen.locked)
			screen.choose(1)
			return play(screen, pool, func(): return screen.babs.runner.playing)
	screen.babs.position = RrkNumberLumberRules.SHORT_FINISH - 1
	screen.choose(1)
	return play(screen, pool, func(): return screen.phase == RrkNumberLumberScreen.Phase.CROSSING)

static func reach_reward(screen: RrkNumberLumberScreen, pool: TlcSoundPool, route: String) -> bool:
	var counter = 2
	if route == "lumber_board_cutscene":
		counter = 6
	screen.session().set_counter(screen.path, counter)
	screen.rules.reward_step(counter, false)
	cross(screen)
	match route:
		"lumber_board_award":
			return play(screen, pool, func(): return screen.talking_babs.player.sequence_name == "Talk")
		"lumber_board_cutscene":
			return play(screen, pool, func(): return screen.reward.cut.active)
	if not play(screen, pool, func(): return screen.reward.offering):
		return false
	if route == "lumber_board_owl_ride":
		screen.reward.accept()
	return true

static func cross(screen: RrkNumberLumberScreen) -> void:
	screen.babs.position = RrkNumberLumberRules.finish_position(screen.board.level) - 1
	screen.choose(screen.board.buttons[0])

static func board_of(log_cells: Array, turtle_cells: Array, grass_cells: Array, level: int = 1) -> RrkNumberLumberBoard:
	var board = RrkNumberLumberBoard.new()
	board.level = level
	board.cells = 33 if level >= RrkNumberLumberRules.LONG_LEVEL else 24
	board.log_cells.assign(log_cells)
	board.turtle_cells.assign(turtle_cells)
	board.grass_cells.assign(grass_cells)
	for choices in RrkNumberLumberRules.BUTTON_CHOICES[level - 1]:
		board.buttons.append(choices[0])
	return board

static func play(screen: RrkNumberLumberScreen, pool: TlcSoundPool, condition: Callable) -> bool:
	for ii in FRAME_LIMIT:
		if condition.call():
			return true
		screen.advance_animation(FRAME_MILLISECONDS)
		if condition.call():
			return true
		for handle in [screen.mattie.handle, screen.talking_babs.handle, screen.babs.handle, screen.reward.owl_handle]:
			if handle != TlcSoundPool.NO_HANDLE:
				pool.stop(handle)
				break
	return condition.call()
