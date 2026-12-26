class_name RrsInformationPages
extends RefCounted

const FIRST = "first_page_or_close_help"
const NEXT = "next_page"
const PREVIOUS = "previous_page"
const CHAPTERS = ["second_chapter", "third_chapter", "fourth_chapter"]
const FIRST_PAGE = 1
const FIRST_LISTED_CHAPTER = 2

var page_counts: Array = []
var page = FIRST_PAGE

static func create(counts: Array) -> RrsInformationPages:
	var pages = RrsInformationPages.new()
	for count in counts:
		pages.page_counts.append(int(count))
	return pages

func open() -> void:
	page = FIRST_PAGE

func next() -> void:
	if page < _chapter_end(_chapter()):
		page += 1

func previous() -> void:
	if page > _chapter_start(_chapter()):
		page -= 1

func open_chapter(chapter: int) -> void:
	page = _chapter_start(chapter)

func first() -> bool:
	if page == FIRST_PAGE:
		return false
	page = FIRST_PAGE
	return true

func controls() -> Array:
	if page == FIRST_PAGE:
		return CHAPTERS + [FIRST]
	var shown = [FIRST]
	if page < _chapter_end(_chapter()):
		shown.append(NEXT)
	if page > _chapter_start(_chapter()):
		shown.append(PREVIOUS)
	return shown

func _chapter() -> int:
	var chapter = 1
	while chapter < page_counts.size() and page > _chapter_end(chapter):
		chapter += 1
	return chapter

func _chapter_start(chapter: int) -> int:
	var start = FIRST_PAGE
	for ii in chapter - 1:
		start += page_counts[ii]
	return start

func _chapter_end(chapter: int) -> int:
	return _chapter_start(chapter) + page_counts[chapter - 1] - 1
