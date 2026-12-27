class_name RrkCampLibraryPrinter
extends RefCounted

const PRINT_KIND = "library"

var screen: RrkCampLibraryScreen = null
var job = RrkPrintJob.new()

func _init(owner_screen: RrkCampLibraryScreen) -> void:
	screen = owner_screen

func begin() -> void:
	if job.is_open() or not screen.session().printing_enabled():
		return
	job.open_pages(screen, screen.face, PRINT_KIND, _compose_pages(), _story_text())

func close() -> bool:
	if not job.is_open():
		return false
	job.close()
	return true

func _title() -> String:
	return screen.rules.table.formats.print_title % screen.session().active_profile

func _compose_pages() -> Array[Image]:
	var pages: Array[Image] = []
	var backdrop = RrkAssets.LIBRARY_BOOK_STORY_BACKGROUND
	for page_index in RrkCampLibraryRules.PAGE_COUNT:
		screen.pages.show_reading(page_index)
		var sprites: Array = screen.pages.pictures.filter(func(picture): return picture != null)
		sprites.append(screen.pages.sentence)
		var page_line: String = screen.rules.table.formats.page_line % (page_index + 1)
		pages.append(RrkPrintPage.compose(screen.module.host.pack, screen.face, backdrop, backdrop, RrkAssets.PRINT_HUB_RECT, sprites, _title(), page_line))
	screen.pages.clear_page()
	return pages

func _story_text() -> String:
	var lines: Array = [_title(), ""]
	for page_index in RrkCampLibraryRules.PAGE_COUNT:
		lines.append(screen.module.host.pack.text(screen.rules.text_key(page_index)))
	return "\n".join(lines) + "\n"
