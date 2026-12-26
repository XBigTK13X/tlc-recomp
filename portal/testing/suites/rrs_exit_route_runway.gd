extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const RUNNING_ROUTE = "runway_running"
const JUMPING_ROUTE = "runway_jumping"
const BURST_ROUTE = "runway_burst"
const STUMBLING_ROUTE = "runway_stumbling"
const FALL_ROUTE = "runway_falling"
const FINISH_PICTURE_ROUTE = "runway_finish_picture"
const FINISH_TUNE_ROUTE = "runway_finish_tune"
const QUIT_ROUTE = "runway_quit_question"
const ROUTES = [RUNNING_ROUTE, JUMPING_ROUTE, BURST_ROUTE, STUMBLING_ROUTE, FALL_ROUTE, FINISH_PICTURE_ROUTE, FINISH_TUNE_ROUTE, QUIT_ROUTE]
const PLAYER = "Exit Route"
const SEED = 3700
const STEP_LIMIT = 60
const FINISH_STEP_LIMIT = 200
const OPENING_STEPS = 14
const RUN = 1

static func reach(module: RrsModule, clock: TlcClock, route: String) -> bool:
	var session = module.session
	for player_name in session.profile_names():
		session.delete_profile(player_name)
	session.add_player(PLAYER)
	session.world_opened()
	session.record().runway = RUN
	session.random.seed = SEED
	module.replace_screen("runway")
	clock.step_ticks(1)
	var screen = module.flow.base_screen() as RrsRunwayScreen
	if screen == null:
		return false
	for ii in OPENING_STEPS:
		_step(clock, screen)
	match route:
		RUNNING_ROUTE:
			return screen.ending == null
		JUMPING_ROUTE:
			module.flow.handle_input(EngineTestSupport.key_press(KEY_UP))
			return _run_until(clock, screen, func(): return screen.runner.is_airborne)
		BURST_ROUTE:
			_place(screen, RrsRunwayObject.Kind.FITTING)
			return _run_until(clock, screen, func(): return screen.course.slots[0] != null and screen.course.slots[0].burst_event > 0)
		STUMBLING_ROUTE:
			_place(screen, RrsRunwayObject.Kind.WRONG)
			return _run_until(clock, screen, func(): return screen.module.sound_handles.has(RrsAssets.RUNWAY_STUMBLE_SOUND))
		FALL_ROUTE:
			_place(screen, RrsRunwayObject.Kind.FALL)
			_step(clock, screen)
			_step(clock, screen)
			return screen.ending != null and not screen.ending.is_picture_done
		FINISH_PICTURE_ROUTE:
			return _finish(clock, screen) and not screen.ending.is_picture_done
		FINISH_TUNE_ROUTE:
			return _finish(clock, screen) and _run_until(clock, screen, func(): return screen.ending.is_picture_done)
		QUIT_ROUTE:
			module.flow.handle_input(EngineTestSupport.key_press(KEY_ESCAPE))
			clock.step_ticks(1)
			return module.flow.top_screen() is RrsQuitQuestion
	return false

static func _finish(clock: TlcClock, screen: RrsRunwayScreen) -> bool:
	for ii in FINISH_STEP_LIMIT:
		if screen.ending != null:
			break
		screen.course.slots.fill(null)
		_step(clock, screen)
	return screen.ending != null and screen.ending.kind == RrsRunwayEnding.Kind.FINISHED

static func _place(screen: RrsRunwayScreen, kind: RrsRunwayObject.Kind) -> void:
	screen.course.slots.fill(null)
	var object = RrsRunwayObject.new(kind, 0, screen.runner.lane)
	object.event = RrsRunwayCourse.HIT_EVENT - 1
	screen.course.slots[0] = object

static func _step(clock: TlcClock, screen: RrsRunwayScreen) -> void:
	clock.advanced.emit(screen.step_timer.period_milliseconds)

static func _run_until(clock: TlcClock, screen: RrsRunwayScreen, condition: Callable) -> bool:
	for ii in STEP_LIMIT:
		if condition.call():
			return true
		_step(clock, screen)
	return condition.call()
