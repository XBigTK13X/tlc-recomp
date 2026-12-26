extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const WORKING_ROUTE = "journal_working"
const SELECTED_ROUTE = "journal_selected"
const LEAVING_ROUTE = "journal_leaving"
const INTRODUCTION_ROUTE = "journal_introduction"
const REGION_ROUTE = "journal_region_line"
const PREVIEW_ROUTE = "journal_preview"
const OPTIONS_ROUTE = "journal_options"
const QUIT_ROUTE = "journal_quit_question"
const ROUTES = [WORKING_ROUTE, SELECTED_ROUTE, LEAVING_ROUTE, INTRODUCTION_ROUTE, REGION_ROUTE, PREVIEW_ROUTE, OPTIONS_ROUTE, QUIT_ROUTE]
const REGION_SPOT = Vector2(200, 60)
const WAIT_MILLISECONDS = 1200
const STEP_MILLISECONDS = 25
const PLAYER = "Exit Route"
const ROOM = 1
const SELECTED_KEYS = 3

static func reach(module: RrsModule, clock: TlcClock, route: String) -> bool:
	var session = module.session
	for player_name in session.profile_names():
		session.delete_profile(player_name)
	session.add_player(PLAYER)
	session.world_opened()
	session.record().activity = ROOM
	module.replace_screen(RrsModule.JOURNAL_SCREEN)
	clock.step_ticks(2)
	var screen = module.flow.base_screen() as RrsJournalScreen
	if screen == null:
		return false
	if route == INTRODUCTION_ROUTE:
		clock.advanced.emit(STEP_MILLISECONDS)
		return screen.talker.line_queue.is_running()
	for ii in SELECTED_KEYS:
		var typed = EngineTestSupport.key_press(KEY_A)
		typed.unicode = "a".unicode_at(0)
		module.flow.handle_input(typed)
	if route == WORKING_ROUTE:
		return screen.state == RrsJournalScreen.State.WORKING
	if route == SELECTED_ROUTE:
		var editor = screen.board.story.editor
		var box = screen.board.story.box
		editor.press(Vector2i(RrsStoryLines.SIDE_MARGIN, editor.line_height + editor.line_height / 2))
		editor.drag(Vector2i(box.size.x, editor.line_height + editor.line_height / 2))
		return editor.has_selection()
	if route == REGION_ROUTE:
		_wait(clock)
		module.flow.handle_input(EngineTestSupport.mouse_press(REGION_SPOT))
		return screen.board.marker != null and screen.talker.line_queue.is_running()
	if route == PREVIEW_ROUTE:
		_control(module, KEY_T)
		_wait(clock)
		clock.step_ticks(2)
		return module.flow.top_screen() is RrsJournalPrint
	if route == OPTIONS_ROUTE:
		_control(module, KEY_P)
		clock.step_ticks(2)
		return module.flow.top_screen() is RrsOptions
	if route == QUIT_ROUTE:
		module.flow.handle_input(EngineTestSupport.key_press(KEY_ESCAPE))
		clock.step_ticks(2)
		return module.flow.top_screen() is RrsQuitQuestion
	var done = EngineTestSupport.key_press(KEY_D)
	done.ctrl_pressed = true
	module.flow.handle_input(done)
	return screen.state == RrsJournalScreen.State.LEAVING

static func _control(module: RrsModule, keycode: Key) -> void:
	var event = EngineTestSupport.key_press(keycode)
	event.ctrl_pressed = true
	module.flow.handle_input(event)

static func _wait(clock: TlcClock) -> void:
	for ii in int(WAIT_MILLISECONDS / float(STEP_MILLISECONDS)):
		clock.advanced.emit(STEP_MILLISECONDS)
