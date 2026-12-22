extends RefCounted

const ROUTES = ["canoe_round_start", "canoe_round_line", "canoe_naming", "canoe_match_sound", "canoe_mismatch", "canoe_idle_talk", "canoe_excited", "canoe_intro", "canoe_award", "canoe_bonus", "canoe_offer", "canoe_pop"]
const POP_ROUTE = "canoe_pop"
const FRAME_MILLISECONDS = 125
const FRAME_LIMIT = 900

static func prepare(session: RrkSession, route: String) -> void:
	if route != "canoe_intro":
		session.mark_intro_played(1)
	if route == "canoe_bonus":
		session.set_counter(1, RrkProgress.BONUS_TRIGGER_COUNT)
	elif route == "canoe_offer":
		session.set_counter(1, 2)

static func reach(screen: RrkCanoeMatchScreen, pool: TlcSoundPool, route: String) -> bool:
	if route == "canoe_intro":
		return screen.locked and screen.reader.active
	if route == POP_ROUTE:
		screen.open_pop()
		return true
	if route == "canoe_round_start":
		return pool.is_active(screen.effect_handle)
	pool.stop(screen.effect_handle)
	if route == "canoe_round_line":
		return screen.reader.active
	if route == "canoe_idle_talk":
		screen.idle(0)
		return screen.mattie.active
	var pairs = matching_pairs(screen.cards.card_round)
	if route == "canoe_naming":
		_click(screen, pairs[0][0])
		return screen.locked and screen.mattie.active
	if route == "canoe_mismatch":
		return open(screen, pool, pairs[0][0]) and open(screen, pool, pairs[1][0]) and screen.hotspots.is_enabled(RrkCanoeMatchCards.spot(pairs[0][0]))
	var count = 1 if route == "canoe_match_sound" else pairs.size()
	for ii in count:
		for cell in pairs[ii]:
			if not open(screen, pool, cell):
				return false
	if route == "canoe_match_sound":
		return pool.is_active(screen.correct_handle)
	if route == "canoe_excited":
		return screen.board_done and screen.locked and screen.reader.active
	return play_reward(screen, pool, func(): return reward_reached(screen, route))

static func reward_reached(screen: RrkCanoeMatchScreen, route: String) -> bool:
	if route == "canoe_award":
		return screen.reward.gopher != null
	if route == "canoe_bonus":
		return screen.reward.mouth != null
	return screen.reward.offering

static func play_reward(screen: RrkCanoeMatchScreen, pool: TlcSoundPool, condition: Callable) -> bool:
	for ii in FRAME_LIMIT:
		if condition.call():
			return true
		screen.advance_animation(FRAME_MILLISECONDS)
		if condition.call():
			return true
		for talker in [screen.reader, screen.mattie]:
			if talker.handle != TlcSoundPool.NO_HANDLE:
				pool.stop(talker.handle)
				break
		if screen.reward.owl_handle != TlcSoundPool.NO_HANDLE:
			pool.stop(screen.reward.owl_handle)
	return false

static func matching_pairs(round_data: RrkCanoeMatchRound) -> Array:
	var pairs: Array = []
	var used: Array = []
	for first_cell in round_data.cards.size():
		if used.has(first_cell):
			continue
		for second_cell in range(first_cell + 1, round_data.cards.size()):
			if not used.has(second_cell) and round_data.cards[first_cell].matches(round_data.cards[second_cell]):
				pairs.append([first_cell, second_cell])
				used.append_array([first_cell, second_cell])
				break
	return pairs

static func open(screen: RrkCanoeMatchScreen, pool: TlcSoundPool, cell: int) -> bool:
	_click(screen, cell)
	for ii in FRAME_LIMIT:
		if not screen.mattie.active:
			return true
		screen.advance_animation(FRAME_MILLISECONDS)
		if screen.mattie.handle != TlcSoundPool.NO_HANDLE:
			pool.stop(screen.mattie.handle)
	return false

static func _click(screen: RrkCanoeMatchScreen, cell: int) -> void:
	screen.on_hotspot(RrkCanoeMatchCards.spot(cell))
