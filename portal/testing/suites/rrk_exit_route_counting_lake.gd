extends RefCounted

const BOARD_ROUTES = ["counting_enter", "counting_prompt", "counting_feedback", "counting_count", "counting_get_trash", "counting_gopher", "counting_goodbye"]
const PART_TWO_ROUTES = ["counting_welcome", "counting_demo", "counting_race", "counting_dialog", "counting_pop", "counting_award", "counting_cut", "counting_owl", "counting_ride"]
const ROUTES = BOARD_ROUTES + PART_TWO_ROUTES
const OVERLAY_ROUTES = ["counting_dialog", "counting_pop"]
const SLOW = 1
const FRAME_MILLISECONDS = 125
const FRAME_LIMIT = 900
const PATH = 5

static func prepare(session: RrkSession, route: String) -> void:
	if not PART_TWO_ROUTES.has(route):
		session.practice = true
		session.set_practice_level(PATH, 4 if route == "counting_count" else 1)
		return
	session.pop_allowed = true
	match route:
		"counting_demo":
			session.practice = true
			session.set_practice_level(PATH, 2)
		"counting_race", "counting_dialog":
			session.practice = true
			session.set_practice_level(PATH, 1)
			session.set_spike_speed(SLOW)
		"counting_cut":
			session.set_counter(PATH, 6)
		"counting_owl", "counting_ride":
			session.set_counter(PATH, 2)

static func reach_part_two(screen: RrkCountingLakeScreen, pool: TlcSoundPool, route: String) -> bool:
	match route:
		"counting_welcome":
			var clip = RrkAssets.counting_lake_sound("RRPICKUP")
			return play(screen, pool, func(): return screen.played_clips.has(clip)) and screen.locked
		"counting_demo":
			return play(screen, pool, func(): return not screen.board.demo_entries.is_empty()) and screen.locked
		"counting_race":
			return finish(screen, pool) and screen.spike.racing
		"counting_dialog":
			if not finish(screen, pool):
				return false
			screen.on_hotspot(RrkCountingLakeScreen.SPIKE_SPOT)
			return true
		"counting_pop":
			if not finish(screen, pool):
				return false
			screen.open_pop()
			return true
	if not finish(screen, pool):
		return false
	screen.lake_stage = 3 if route == "counting_award" else (1 if route == "counting_cut" else 5)
	screen.rounds_in_stage = RrkCountingLakeScreen.ROUNDS_PER_STAGE - 1
	screen.next_board()
	if not finish(screen, pool):
		return false
	for index in right_indices(screen):
		screen.on_hotspot(RrkCountingLakeBoard.spot(index))
	screen.on_hotspot(RrkCountingLakeScreen.SUBMIT_SPOT)
	match route:
		"counting_award":
			return play(screen, pool, func(): return screen.gopher.visible and screen.gopher.sequence_name == "Reward")
		"counting_cut":
			return play(screen, pool, func(): return screen.reward.cut.active)
	if not play(screen, pool, func(): return screen.reward.offering):
		return false
	if route == "counting_ride":
		screen.on_hotspot(RrkCountingLakeReward.OWL_SPOT)
	return true

static func reach(screen: RrkCountingLakeScreen, pool: TlcSoundPool, route: String) -> bool:
	if PART_TWO_ROUTES.has(route):
		return reach_part_two(screen, pool, route)
	if route == "counting_enter":
		return screen.locked and screen.mattie_player.sequence_name == "Enter"
	if not play(screen, pool, func(): return screen.boat_player.sequence_name != "Wave" and not screen.mattie_player.sequence_name == "Enter" and screen.talker.speaking()):
		return false
	if route == "counting_prompt":
		return screen.locked
	if not finish(screen, pool):
		return false
	if route == "counting_goodbye":
		screen.on_hotspot(RrkCountingLakeScreen.LEAVE_SPOT)
		return screen.locked and screen.talker.active
	var indices = right_indices(screen)
	if route == "counting_feedback":
		screen.on_hotspot(RrkCountingLakeBoard.spot(0))
		screen.on_hotspot(RrkCountingLakeScreen.SUBMIT_SPOT)
		return screen.locked and screen.talker.active
	for index in indices:
		screen.on_hotspot(RrkCountingLakeBoard.spot(index))
	screen.on_hotspot(RrkCountingLakeScreen.SUBMIT_SPOT)
	if route == "counting_count":
		return play(screen, pool, func(): return not screen.board.outlines.is_empty())
	if route == "counting_get_trash":
		return play(screen, pool, func(): return screen.boat_player.sequence_name == "GetTrash")
	screen.rounds_in_stage = RrkCountingLakeScreen.ROUNDS_PER_STAGE - 1
	return play(screen, pool, func(): return screen.gopher.visible)

static func finish(screen: RrkCountingLakeScreen, pool: TlcSoundPool) -> bool:
	return play(screen, pool, func(): return not screen.locked)

static func play(screen: RrkCountingLakeScreen, pool: TlcSoundPool, condition: Callable) -> bool:
	for ii in FRAME_LIMIT:
		if condition.call():
			return true
		screen.advance_animation(FRAME_MILLISECONDS)
		if condition.call():
			return true
		for speaker in [screen.talker.mattie, screen.talker.boat]:
			if speaker.handle != TlcSoundPool.NO_HANDLE and not condition.call():
				pool.stop(speaker.handle)
	return false

static func right_indices(screen: RrkCountingLakeScreen) -> Array:
	var round_data = screen.card_round
	var indices: Array = []
	for index in round_data.pieces.size():
		var piece = round_data.pieces[index]
		if round_data.level == 4:
			if index < 2:
				indices.append(index)
		elif round_data.level > 1:
			if piece.size == round_data.size and piece.kind == round_data.kind:
				indices.append(index)
		elif piece.kind == round_data.kind and indices.size() < round_data.target:
			indices.append(index)
	return indices
