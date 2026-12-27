class_name RrkPopPages
extends RefCounted

const SPOT_PREFIX = "page_"
const STATE_PAD = 0
const STATE_TOPICS = 1
const FIRST_BOOK_STATE = 2
const TOPICS_PAGE_POSITION = Vector2i(201, 90)

var screen: RrkCampScreen = null
var state = STATE_PAD
var page = 0
var art: RrkAnimationPlayer = null
var buttons: Dictionary = {}

static func spot_for(button_name: String) -> String:
	return SPOT_PREFIX + button_name

func is_active() -> bool:
	return state != STATE_PAD

func book_index() -> int:
	return state - FIRST_BOOK_STATE

func page_count() -> int:
	return RrkAssets.POP_BOOK_PAGES[book_index()]

func open_topics() -> void:
	_build()
	state = STATE_TOPICS
	page = 0
	art.show_cel(RrkAssets.POP_TOPICS_PAGE_FIRST_CEL)
	art.set_placed_position(TOPICS_PAGE_POSITION)
	_refresh()

func open_book(index: int) -> void:
	if state != STATE_TOPICS or index < 0 or index >= RrkAssets.POP_BOOK_PAGES.size():
		return
	state = FIRST_BOOK_STATE + index
	page = 0
	_show_page()
	_refresh()

func step(delta: int) -> void:
	if state < FIRST_BOOK_STATE:
		return
	page = RrkPopRules.book_page(page, page_count(), delta)
	_show_page()

func done() -> void:
	if state >= FIRST_BOOK_STATE:
		open_topics()
	elif state == STATE_TOPICS:
		state = STATE_PAD
		page = 0
		_refresh()

func on_hotspot(spot_name: String) -> bool:
	if not spot_name.begins_with(SPOT_PREFIX):
		return false
	var button_name = spot_name.trim_prefix(SPOT_PREFIX)
	if RrkAssets.POP_TOPIC_BUTTONS.has(button_name):
		open_book(RrkAssets.POP_TOPIC_BUTTONS.find(button_name))
	elif button_name == "next":
		step(1)
	elif button_name == "back":
		step(-1)
	elif button_name == "done":
		done()
	return true

func visible_buttons() -> Array:
	var names: Array = []
	for button_name in buttons:
		if buttons[button_name].visible:
			names.append(button_name)
	return names

func release() -> void:
	buttons.clear()
	art = null
	state = STATE_PAD

func _build() -> void:
	if art != null:
		return
	art = screen.load_sheet(RrkAssets.POP_PAGES, RrkAssets.POP_PAGE_ART_LAYER)
	for button_name in RrkAssets.POP_PAGE_BUTTONS:
		var button = screen.load_sheet(RrkAssets.POP_PAGE_BUTTONS[button_name], RrkAssets.POP_PAGE_BUTTON_LAYER)
		button.set_placed_position(RrkAssets.POP_PAGE_BUTTON_POSITIONS[button_name])
		buttons[button_name] = button
		var bounds = Rect2i(button.placed_position(), button.cel_regions[0].size)
		screen.hotspots.add_predicate(spot_for(button_name), bounds, func(point): return button.current_cel_pixel(Vector2(point)))
		screen.add_button_face(spot_for(button_name), button, 0)

func _show_page() -> void:
	var placement = art.sequences[RrkAssets.SEQUENCE_POP_PAGES[book_index() + 1]].placements[page]
	art.show_cel(int(placement.frame))
	art.set_placed_position(Vector2i(int(placement.x), int(placement.y)))

func _refresh() -> void:
	screen.set_pad_visible(state == STATE_PAD)
	art.visible = state != STATE_PAD
	var shown: Array = []
	if state == STATE_TOPICS:
		shown = RrkAssets.POP_TOPIC_BUTTONS + ["done"]
	elif state >= FIRST_BOOK_STATE:
		shown = ["next", "back", "done"]
	for button_name in buttons:
		buttons[button_name].visible = shown.has(button_name)
		screen.hotspots.set_enabled(spot_for(button_name), shown.has(button_name))
