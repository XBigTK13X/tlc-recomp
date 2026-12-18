extends RefCounted

const ROUTES = ["clock_instructions", "clock_short_line", "clock_second_question", "clock_wrong", "clock_right", "clock_recap", "clock_cheer"]
const FRAME_MILLISECONDS = 125
const FRAME_LIMIT = 900
const State = RrkCampClockScreen.State

static func reach(screen: RrkCampClockScreen, pool: TlcSoundPool, route: String) -> bool:
	if route == "clock_instructions":
		return screen.locked and screen.intro_handle != TlcSoundPool.NO_HANDLE
	if route == "clock_short_line":
		return screen.state == State.INTRO and screen.talker.active
	if not _play(screen, pool, func(): return screen.state == State.ASKING and not screen.locked):
		return false
	if route == "clock_second_question":
		return screen.talker.active
	if route == "clock_wrong":
		var wrong = screen.shown_sets.filter(func(number): return number != screen.rules.answer_set())[0]
		screen.on_hotspot(RrkCampClockScreen.PICTURE_SPOTS[screen.shown_sets.find(wrong)])
		return screen.state == State.WRONG
	var rounds = 1 if route == "clock_right" else RrkCampClockRules.STORY_ROUNDS
	for round_index in rounds:
		if not _play(screen, pool, func(): return screen.state == State.ASKING and not screen.locked):
			return false
		var picture_index = screen.shown_sets.find(screen.rules.answer_set())
		screen.on_hotspot(RrkCampClockScreen.PICTURE_SPOTS[picture_index])
		if route == "clock_right":
			return screen.pictures[picture_index].playing
		if not _play(screen, pool, func(): return screen.state != State.RIGHT):
			return false
	if route == "clock_recap":
		return _play(screen, pool, func(): return screen.recap_index == 1)
	return _play(screen, pool, func(): return screen.state == State.CHEER)

static func _play(screen: RrkCampClockScreen, pool: TlcSoundPool, condition: Callable) -> bool:
	for ii in FRAME_LIMIT:
		if condition.call():
			return true
		screen.advance_animation(FRAME_MILLISECONDS)
		if not condition.call() and screen.talker.handle != TlcSoundPool.NO_HANDLE:
			pool.stop(screen.talker.handle)
	return condition.call()
