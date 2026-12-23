class_name RrfOptionsPages
extends RefCounted

const REST_SPOT = "rest"
const PAPER_SPOT = "paper"
const CORNER_SPOT = "corner"
const BACK_SPOT = "back"
const CLOSE_SPOT = "close"
const PREVIOUS_SPOT = "previous"
const NEXT_SPOT = "next"
const BOOK_SPOT = "book_"

var page = RrfOptionsRules.Page.MENU
var book_index = 0
var page_index = 0
var slide_index = 0
var buttons: RrfOptionsButtons = null
var art: TlcActor = null
var picture: Sprite2D = null
var _screen: RrfScreen = null
var _table: Dictionary = {}

static func create(screen: RrfScreen, options_table: Dictionary) -> RrfOptionsPages:
	var pages = RrfOptionsPages.new()
	pages._screen = screen
	pages._table = options_table
	pages.buttons = RrfOptionsButtons.create(screen)
	return pages

func book_page_count() -> int:
	return int(_table.books.books[book_index].pages)

func show_menu() -> void:
	_start(RrfOptionsRules.Page.MENU)
	for button in _table.menu.buttons:
		buttons.add(str(button.choice), str(_table.menu.sheet), int(button.frame))

func show_picture() -> void:
	_start(RrfOptionsRules.Page.PICTURE)
	picture = Sprite2D.new()
	picture.centered = false
	picture.use_parent_material = true
	picture.texture = _screen.stage.pack.background_texture(str(_table.picture.picture))
	_screen.add_widget(picture)
	buttons.add_above_widgets(BACK_SPOT, str(_table.picture.sheet), 0)

func show_books() -> void:
	_start(RrfOptionsRules.Page.BOOKS)
	_show_art(str(_table.books.animation), 0)
	for ii in _table.books.books.size():
		buttons.add(BOOK_SPOT + str(ii), str(_table.books.sheet), int(_table.books.books[ii].frame))
	buttons.add(CLOSE_SPOT, str(_table.books.sheet), int(_table.books.close_frame))

func show_book(index: int, shown_page: int = 0) -> void:
	book_index = index
	_start(RrfOptionsRules.Page.BOOK)
	page_index = shown_page
	_show_art(str(_table.books.books[index].animation), page_index)
	if RrfOptionsRules.shows_previous(page_index):
		buttons.add(PREVIOUS_SPOT, str(_table.books.page_sheet), RrfAssets.OptionsPageFrame.PREVIOUS)
	if RrfOptionsRules.shows_next(page_index, book_page_count()):
		buttons.add(NEXT_SPOT, str(_table.books.page_sheet), RrfAssets.OptionsPageFrame.NEXT)
	buttons.add(CLOSE_SPOT, str(_table.books.sheet), int(_table.books.close_frame))

func turn(step: int) -> void:
	show_book(book_index, RrfOptionsRules.turn_page(page_index, step, book_page_count()))

func show_slides() -> void:
	_start(RrfOptionsRules.Page.SLIDES)
	slide_index = 0
	_show_art(str(_table.slides.animation), slide_index)

func advance_slide() -> bool:
	var next = RrfOptionsRules.next_slide(slide_index, int(_table.slides.count))
	if next == RrfOptionsRules.NO_SLIDE:
		return false
	slide_index = next
	art.show_frame(0, slide_index)
	return true

func _show_art(sheet_key: String, frame: int) -> void:
	art = _screen.create_placed_actor(sheet_key, RrfAssets.OPTIONS_PAGE_LAYER, Vector2i.ZERO)
	art.show_frame(0, frame)

func _start(next_page: RrfOptionsRules.Page) -> void:
	buttons.clear()
	if art != null:
		_screen.release_actor(art)
		art = null
	if picture != null:
		_screen.release_widget(picture)
		picture = null
	page = next_page
	_screen.hotspots.clear()
	if page == RrfOptionsRules.Page.PICTURE:
		return
	_screen.hotspots.add_rect(REST_SPOT, _screen.full_screen())
	_screen.hotspots.add_rect(PAPER_SPOT, RrfAssets.OPTIONS_PAPER_RECT)
	_screen.hotspots.add_rect(CORNER_SPOT, RrfAssets.OPTIONS_CORNER_RECT)
