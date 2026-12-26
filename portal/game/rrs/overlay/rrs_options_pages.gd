class_name RrsOptionsPages
extends RefCounted

var layout: Dictionary = {}
var pages: RrsInformationPages = null
var is_open = false
var text_actor: TlcActor = null
var _screen: RrsScreen = null

static func create(screen: RrsScreen, text_layout: Dictionary) -> RrsOptionsPages:
	var created = RrsOptionsPages.new()
	created._screen = screen
	created.layout = text_layout
	created.pages = RrsInformationPages.create(text_layout.page_counts)
	return created

func open() -> void:
	is_open = true
	pages.open()
	show_page()

func close() -> void:
	is_open = false
	if text_actor != null:
		_screen.release_actor(text_actor)
		text_actor = null

func show_page() -> void:
	var section: Array = layout.sections[pages.page - 1].section
	var font = _screen.stage.pack.font(RrsAssets.SHELL_PAGE_FONT)
	var drawn = RrsTextLayout.create(font, layout, int(section[0]), int(section[1]), RrsAssets.OPTIONS_TEXT_INK, RrsAssets.OPTIONS_MARKED_INK)
	if text_actor == null:
		text_actor = _screen.add_actor(TlcActor.new(), RrsAssets.OPTIONS_PAGE_LAYER)
	text_actor.load_sheet(drawn.create_sheet())
	text_actor.set_base_position(drawn.origin)
	text_actor.show_event(0)
