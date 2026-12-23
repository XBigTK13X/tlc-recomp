class_name RrfOptionsRules
extends RefCounted

enum Page { MENU, PICTURE, BOOKS, BOOK, SLIDES }
enum Result { STAY, RETURN, SIGN_IN, QUIT }

const CLOSE = -1
const NO_SLIDE = -1
const HUB_SCREEN = "hub"
const SIGN_IN_SCREEN = "sign_in"
const LEAVE_ROUTE = "leave"

static func turn_page(page_index: int, step: int, page_count: int) -> int:
	return clampi(page_index + step, 0, page_count - 1)

static func shows_previous(page_index: int) -> bool:
	return page_index > 0

static func shows_next(page_index: int, page_count: int) -> bool:
	return page_index < page_count - 1

static func back_target(page: Page) -> int:
	match page:
		Page.MENU:
			return CLOSE
		Page.BOOK:
			return Page.BOOKS
	return Page.MENU

static func next_slide(slide_index: int, count: int) -> int:
	return slide_index + 1 if slide_index + 1 < count else NO_SLIDE

static func route_for(result: Result, screen_name: String) -> String:
	match result:
		Result.RETURN:
			return "" if screen_name == HUB_SCREEN else HUB_SCREEN
		Result.SIGN_IN:
			return SIGN_IN_SCREEN
		Result.QUIT:
			return LEAVE_ROUTE
	return ""
