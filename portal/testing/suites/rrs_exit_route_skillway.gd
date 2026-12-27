extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const STANDING_ROUTE = "skillway_standing"
const MOVING_ROUTE = "skillway_moving"
const REACHING_ROUTE = "skillway_reaching"
const NEW_PICTURE_ROUTE = "skillway_new_picture"
const LINE_ROUTE = "skillway_line"
const PRAISE_ROUTE = "skillway_praise"
const BONUS_ROUTE = "skillway_bonus"
const FALL_ROUTE = "skillway_fall"
const BEZEL_ROUTE = "skillway_bezel"
const QUIT_ROUTE = "skillway_quit"
const PIT_ROUTE = "skillway_pit_fall"
const ROUTES = [STANDING_ROUTE, MOVING_ROUTE, REACHING_ROUTE, NEW_PICTURE_ROUTE, LINE_ROUTE, PRAISE_ROUTE, BONUS_ROUTE, FALL_ROUTE, BEZEL_ROUTE, QUIT_ROUTE, PIT_ROUTE]
const BONUS_PLACE = 10
const PLAYER = "Exit Route"
const STEP_MILLISECONDS = 84
const STEP_LIMIT = 200
const SECOND_PLACE = 1
const PLACE_COUNT = 30

static func reach(module: RrsModule, clock: TlcClock, route: String) -> bool:
	var session = module.session
	for player_name in session.profile_names():
		session.delete_profile(player_name)
	session.add_player(PLAYER)
	session.world_opened()
	session.record().skillway = BONUS_PLACE if route == BONUS_ROUTE else SECOND_PLACE
	module.replace_screen("skillway")
	clock.step_ticks(2)
	var screen = module.flow.base_screen() as RrsSkillwayScreen
	if screen == null:
		return false
	var start: int = screen.movement.picture
	match route:
		STANDING_ROUTE:
			return screen.movement.figure.is_standing()
		MOVING_ROUTE:
			module.flow.handle_input(EngineTestSupport.key_press(KEY_LEFT))
			return _run_until(clock, func(): return not screen.movement.figure.is_standing())
		REACHING_ROUTE:
			module.flow.handle_input(EngineTestSupport.key_press(KEY_SPACE))
			return _run_until(clock, func(): return screen.movement.reaching)
		NEW_PICTURE_ROUTE:
			module.flow.handle_input(EngineTestSupport.key_press(KEY_LEFT))
			return _run_until(clock, func(): return screen.movement.picture != start)
		LINE_ROUTE:
			return _run_until(clock, func(): return screen.talker.queue.is_running())
		PRAISE_ROUTE:
			return _reach_praise(screen, clock)
		BONUS_ROUTE:
			screen.bonus.flight.allowed = true
			return _run_until(clock, func(): return screen.bonus.flight.is_visible())
		FALL_ROUTE:
			for ii in STEP_LIMIT:
				screen.talker.hurt()
				if screen.talker.pending_hurt != "":
					return true
		PIT_ROUTE:
			return _reach_pit(module, clock)
		BEZEL_ROUTE:
			module.show_screen("bezel")
			clock.step_ticks(2)
			return module.flow.top_screen() is RrsBezel
		QUIT_ROUTE:
			screen.open_quit_question()
			clock.step_ticks(2)
			return module.flow.top_screen() is RrsQuitQuestion
	return false

static func _reach_pit(module: RrsModule, clock: TlcClock) -> bool:
	for place in PLACE_COUNT:
		module.session.record().skillway = place
		module.replace_screen("skillway")
		clock.step_ticks(2)
		var movement = (module.flow.base_screen() as RrsSkillwayScreen).movement
		for number in movement.pictures:
			if not movement.has_picture_region(number, RrsAssets.SKILLWAY_REGION_PIT):
				continue
			movement.change_picture(number)
			movement.figure.front_to(movement.rectangle_of(RrsAssets.SKILLWAY_REGION_PIT).end.x - 1)
			return movement.falls.pit_test() and movement.is_locked
	return false

static func _reach_praise(screen: RrsSkillwayScreen, clock: TlcClock) -> bool:
	for ii in STEP_LIMIT:
		screen.talker.queue.stop()
		screen.talker.state = RrsSkillwayTalker.State.WAIT
		screen.talker.request_praise(TlcSoundPool.NO_HANDLE)
		clock.advanced.emit(STEP_MILLISECONDS)
		if screen.talker.state == RrsSkillwayTalker.State.PRAISE:
			return true
	return false

static func _run_until(clock: TlcClock, condition: Callable) -> bool:
	for ii in STEP_LIMIT:
		if condition.call():
			return true
		clock.advanced.emit(STEP_MILLISECONDS)
	return condition.call()
