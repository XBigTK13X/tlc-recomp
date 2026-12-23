extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const MENU_ROUTE = "options_menu"
const PICTURE_ROUTE = "options_picture"
const BOOK_ROUTE = "options_book_page"
const SLIDES_ROUTE = "options_slides"
const QUESTION_ROUTE = "options_question"
const RETURN_ROUTE = "options_return_voice"
const ROUTES = [MENU_ROUTE, PICTURE_ROUTE, BOOK_ROUTE, SLIDES_ROUTE, QUESTION_ROUTE, RETURN_ROUTE]
const PROFILE_NAME = "Amy"
const PRESS_TICKS = 2

static func prepare(module: RrfModule) -> bool:
	module.session.delete_profile(PROFILE_NAME)
	if not module.session.create_profile(PROFILE_NAME) or not module.session.sign_in(PROFILE_NAME):
		return false
	module.session.clear_first_visit("hub")
	return true

static func reach(module: RrfModule, clock: TlcClock, route: String) -> bool:
	clock.step_ticks(1)
	module.show_screen("options")
	clock.step_ticks(1)
	var board = module.flow.top_screen() as RrfOptionsBoard
	if board == null:
		return false
	match route:
		PICTURE_ROUTE:
			_choose(module, clock, RrfOptionsBoard.PICTURE_CHOICE)
			return board.pages.page == RrfOptionsRules.Page.PICTURE
		BOOK_ROUTE:
			_choose(module, clock, RrfOptionsBoard.BOOKS_CHOICE)
			_choose(module, clock, RrfOptionsPages.BOOK_SPOT + "0")
			return board.pages.page == RrfOptionsRules.Page.BOOK
		SLIDES_ROUTE:
			_choose(module, clock, RrfOptionsBoard.SLIDES_CHOICE)
			return board.pages.page == RrfOptionsRules.Page.SLIDES
		QUESTION_ROUTE:
			_choose(module, clock, RrfOptionsBoard.QUIT_CHOICE)
			clock.step_ticks(1)
			return module.flow.top_screen() is RrfQuestionBox
		RETURN_ROUTE:
			_choose(module, clock, RrfOptionsBoard.RETURN_CHOICE)
			return board.state == RrfOptionsBoard.State.RETURNING
	return true

static func _choose(module: RrfModule, clock: TlcClock, spot_name: String) -> void:
	var board = module.flow.top_screen()
	module.flow.handle_input(EngineTestSupport.mouse_press(Vector2(board.hotspots.spot_rect(spot_name).get_center())))
	clock.step_ticks(PRESS_TICKS)
