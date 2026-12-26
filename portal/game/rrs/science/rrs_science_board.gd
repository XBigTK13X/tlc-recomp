class_name RrsScienceBoard
extends RefCounted

signal press_finished(left: bool)

const EVENT_DIM = 1
const EVENT_READY = 2
const HELPER_CLOSED = 1
const READ_UP = 1
const REGION_KIND = "sequence_region"

var composition: RrsComposition = null
var helper: TlcActor = null
var read_button: TlcActor = null
var left_button: TlcActor = null
var right_button: TlcActor = null
var picture: TlcActor = null
var passage: TlcActor = null
var passage_section = 0
var buttons_on = false
var left_rect = Rect2i()
var right_rect = Rect2i()
var helper_rect = Rect2i()
var read_rect = Rect2i()
var book_rect = Rect2i()
var _screen: RrsScreen = null
var _layout: Dictionary = {}
var _pressed: TlcActor = null

static func create(screen: RrsScreen, level_row: Dictionary) -> RrsScienceBoard:
	var board = RrsScienceBoard.new()
	board._screen = screen
	board._build(level_row)
	return board

func ready() -> void:
	_pressed = null
	buttons_on = true
	left_button.show_event(EVENT_READY)
	right_button.show_event(EVENT_READY)

func dim() -> void:
	_pressed = null
	buttons_on = false
	left_button.show_event(EVENT_DIM)
	right_button.show_event(EVENT_DIM)

func press(left: bool) -> void:
	_pressed = left_button if left else right_button
	_pressed.show_event(EVENT_READY)
	_pressed.resume()

func rest(left: bool) -> void:
	_pressed = null
	(left_button if left else right_button).show_event(EVENT_DIM)

func open_helper() -> void:
	helper.show_event(HELPER_CLOSED)
	helper.resume()

func close_helper() -> void:
	helper.show_event(HELPER_CLOSED)

func press_read_button() -> void:
	read_button.show_event(READ_UP)
	read_button.resume()

func show_passage(section: int) -> void:
	passage_section = section
	picture.show_event(section)
	var font = _screen.stage.pack.font(RrsAssets.SCIENCE_TEXT_FONT)
	var drawn = RrsTextLayout.create(font, _layout, section, 0, RrsAssets.SCIENCE_TEXT_INK, RrsAssets.SCIENCE_TEXT_INK)
	passage.load_sheet(drawn.create_sheet())
	passage.set_base_position(drawn.origin)
	passage.show_event(0)

func button_at(location: Vector2i) -> String:
	if not buttons_on:
		return ""
	if left_rect.has_point(location):
		return "left"
	if right_rect.has_point(location):
		return "right"
	return ""

func covers(location: Vector2i) -> bool:
	return [left_rect, right_rect, helper_rect, read_rect, book_rect].any(func(rectangle): return rectangle.has_point(location))

func _build(level_row: Dictionary) -> void:
	composition = _screen.composition(str(level_row.composition))
	composition.build(_screen)
	_layout = _screen.module.text_layout(str(level_row.text))
	helper = composition.actor(RrsAssets.SCIENCE_HELPER)
	read_button = composition.actor(RrsAssets.SCIENCE_READ_BUTTON)
	left_button = composition.row_actor(_row_among(RrsAssets.SCIENCE_LEFT_BUTTONS))
	right_button = composition.row_actor(_row_among(RrsAssets.SCIENCE_RIGHT_BUTTONS))
	picture = composition.row_actor(_row_among(RrsAssets.SCIENCE_PICTURES))
	for row_index in composition.rows.size():
		if int(composition.rows[row_index].lookup_number) == RrsAssets.SCIENCE_UNUSED and composition.row_actor(row_index) != null:
			composition.row_actor(row_index).hide_actor()
	left_rect = _click_rect(RrsAssets.SCIENCE_LEFT_BUTTONS)
	right_rect = _click_rect(RrsAssets.SCIENCE_RIGHT_BUTTONS)
	helper_rect = composition.row_rect(composition.find_row(RrsAssets.SCIENCE_HELPER))
	read_rect = composition.row_rect(composition.find_row(RrsAssets.SCIENCE_READ_BUTTON))
	book_rect = composition.region(RrsAssets.SCIENCE_BOOK_REGION)
	passage = _screen.add_actor(TlcActor.new(), RrsAssets.SCIENCE_TEXT_LAYER)
	left_button.held.connect(_on_button_held.bind(true))
	right_button.held.connect(_on_button_held.bind(false))
	helper.show_event(HELPER_CLOSED)
	read_button.show_event(READ_UP)

func _row_among(lookup_numbers: Array) -> int:
	for row_index in composition.rows.size():
		if int(composition.rows[row_index].lookup_number) in lookup_numbers:
			return row_index
	return -1

func _click_rect(lookup_numbers: Array) -> Rect2i:
	for row_index in composition.rows.size():
		var row: Dictionary = composition.rows[row_index]
		if row.kind == REGION_KIND and absi(int(row.lookup_number)) in lookup_numbers:
			return composition.row_rect(row_index)
	return Rect2i()

func _on_button_held(left: bool) -> void:
	if _pressed != (left_button if left else right_button):
		return
	_pressed = null
	press_finished.emit(left)
