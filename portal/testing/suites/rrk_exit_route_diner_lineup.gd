extends RefCounted

const ROUTES = ["diner_held", "diner_talk", "diner_praise", "diner_hint_lines", "diner_mattie_hint", "diner_pop", "diner_intro", "diner_delivery", "diner_award", "diner_offer", "diner_cut", "diner_ride"]
const POP_ROUTE = "diner_pop"
const REWARD_ROUTES = ["diner_award", "diner_offer", "diner_cut", "diner_ride"]
const FRAME_MILLISECONDS = 125
const FRAME_LIMIT = 900

static func reach(screen: RrkDinerLineupScreen, pool: TlcSoundPool, route: String) -> bool:
	if route == "diner_intro":
		return screen.locked and screen.pierre.active
	screen.finish_speaking()
	if route in REWARD_ROUTES:
		return reach_reward(screen, pool, route)
	match route:
		"diner_delivery":
			screen.new_round()
			return screen.upcoming != null
		"diner_held":
			screen.board.pick_up(0, screen.board.items[0].placed_position())
			return screen.board.held == 0
		"diner_talk":
			screen.click_pierre()
			return screen.pierre.active
		POP_ROUTE:
			screen.open_pop()
			return true
		"diner_praise":
			fill_shelf(screen, screen.board.dealt.answer)
			return screen.locked and screen.pierre.active
	var backwards = screen.board.dealt.answer.duplicate()
	backwards.reverse()
	fill_shelf(screen, backwards)
	if route == "diner_hint_lines":
		return screen.locked and screen.pierre.active
	for ii in 40:
		for talker in [screen.pierre, screen.mattie]:
			if talker.handle != TlcSoundPool.NO_HANDLE:
				pool.stop(talker.handle)
		screen.advance_animation(1000)
		if not screen.locked:
			break
	fill_shelf(screen, backwards)
	return screen.locked and screen.mattie.active

static func reach_reward(screen: RrkDinerLineupScreen, pool: TlcSoundPool, route: String) -> bool:
	var counter = 2
	if route == "diner_cut":
		counter = RrkProgress.BONUS_TRIGGER_COUNT
	screen.session().set_counter(screen.path, counter)
	screen.rules.reward_step(counter, false)
	screen.deal_round()
	fill_shelf(screen, screen.board.dealt.answer)
	if route == "diner_cut":
		return play(screen, pool, func(): return screen.leaving)
	if route == "diner_award":
		return play(screen, pool, func(): return screen.reward.gopher != null and screen.reward.gopher.sequence_name == "Reward")
	if not play(screen, pool, func(): return screen.reward.offering):
		return false
	if route == "diner_ride":
		screen.reward.accept()
	return true

static func play(screen: RrkDinerLineupScreen, pool: TlcSoundPool, condition: Callable) -> bool:
	for ii in FRAME_LIMIT:
		if condition.call():
			return true
		screen.advance_animation(FRAME_MILLISECONDS)
		if condition.call():
			return true
		for handle in [screen.pierre.handle, screen.mattie.handle, screen.delivery_handle, screen.reward.owl_handle]:
			if handle != TlcSoundPool.NO_HANDLE:
				pool.stop(handle)
				break
	return condition.call()

static func fill_shelf(screen: RrkDinerLineupScreen, frames: Array) -> void:
	for slot in frames.size():
		if screen.board.shelf[slot] == RrkDinerLineupBoard.EMPTY:
			move_item(screen, item_on_counter(screen, frames[slot]), RrkDinerLineupDrop.Target.SHELF, slot)

static func item_on_counter(screen: RrkDinerLineupScreen, frame: int) -> int:
	for item in screen.board.counter:
		if item != RrkDinerLineupBoard.EMPTY and screen.board.items[item].current_cel == frame:
			return item
	return RrkDinerLineupBoard.EMPTY

static func move_item(screen: RrkDinerLineupScreen, item: int, target: int, slot: int) -> void:
	if item == RrkDinerLineupBoard.EMPTY:
		return
	var start: Vector2i = screen.board.items[item].placed_position()
	screen.board.pick_up(item, start)
	screen._pointer = screen.board.slot_position(item, target, slot)
	screen._drop()
