class_name RrsMirrorBoard
extends RefCounted

signal press_finished(left: bool)

const EVENT_DIM = 1
const EVENT_READY = 2
const HELPER_CLOSED = 1
const HELPER_OPEN = 4
const PICTURE_EVENT = 1
const REGION_KIND = "sequence_region"

var composition: RrsComposition = null
var panel: TlcActor = null
var helper: TlcActor = null
var demonstration: TlcActor = null
var left_button: TlcActor = null
var right_button: TlcActor = null
var left_picture: TlcActor = null
var right_picture: TlcActor = null
var sentence: TlcActor = null
var sentence_section = 0
var buttons_on = false
var helper_rect = Rect2i()
var rest_rect = Rect2i()
var _screen: RrsScreen = null
var _layout: Dictionary = {}
var _left_rect = Rect2i()
var _right_rect = Rect2i()
var _pressed: TlcActor = null

static func create(screen: RrsScreen, level_row: Dictionary) -> RrsMirrorBoard:
	var board = RrsMirrorBoard.new()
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

func point(left: bool) -> void:
	dim()
	(left_button if left else right_button).show_event(EVENT_READY)

func hide_for_demonstration() -> void:
	dim()
	_hide_sentence()

func open_helper() -> void:
	helper.show_event(HELPER_CLOSED)
	helper.resume()

func close_helper() -> void:
	helper.show_event(HELPER_OPEN)
	helper.resume()

func press(left: bool) -> void:
	_pressed = left_button if left else right_button
	_pressed.show_event(EVENT_READY)
	_pressed.resume()

func rest(left: bool) -> void:
	_pressed = null
	(left_button if left else right_button).show_event(EVENT_DIM)

func show_demo(event_index: int) -> void:
	_hide_sentence()
	left_picture.hide_actor()
	right_picture.hide_actor()
	demonstration.show_event(event_index)

func show_explanation(left: bool) -> void:
	_hide_sentence()
	dim()
	demonstration.hide_actor()
	var shown = left_picture if left else right_picture
	var hidden = right_picture if left else left_picture
	hidden.hide_actor()
	shown.show_event(PICTURE_EVENT)

func show_sentence(section: int) -> void:
	demonstration.hide_actor()
	left_picture.hide_actor()
	right_picture.hide_actor()
	panel.show_event(PICTURE_EVENT)
	sentence_section = section
	var font = _screen.stage.pack.font(RrsAssets.MIRROR_TEXT_FONT)
	var drawn = RrsTextLayout.create(font, _layout, section, 0, RrsAssets.MIRROR_TEXT_INK, RrsAssets.MIRROR_TEXT_INK)
	sentence.load_sheet(drawn.create_sheet())
	sentence.set_base_position(drawn.origin)
	sentence.show_event(0)

func button_at(location: Vector2i) -> String:
	if not buttons_on:
		return ""
	if _left_rect.has_point(location):
		return "left"
	if _right_rect.has_point(location):
		return "right"
	return ""

func _build(level_row: Dictionary) -> void:
	composition = _screen.composition(str(level_row.composition))
	composition.build(_screen)
	_layout = _screen.module.text_layout(str(level_row.text))
	panel = composition.actor(RrsAssets.MIRROR_PANEL)
	helper = composition.actor(RrsAssets.MIRROR_HELPER)
	demonstration = composition.row_actor(_row_among(RrsAssets.MIRROR_DEMOS))
	left_button = composition.row_actor(_row_among(RrsAssets.MIRROR_LEFT_BUTTONS))
	right_button = composition.row_actor(_row_among(RrsAssets.MIRROR_RIGHT_BUTTONS))
	left_picture = composition.row_actor(_row_among(RrsAssets.MIRROR_LEFT_PICTURES))
	right_picture = composition.row_actor(_row_among(RrsAssets.MIRROR_RIGHT_PICTURES))
	for row_index in composition.rows.size():
		if int(composition.rows[row_index].lookup_number) == RrsAssets.MIRROR_UNUSED and composition.row_actor(row_index) != null:
			composition.row_actor(row_index).hide_actor()
	_left_rect = _click_rect(RrsAssets.MIRROR_LEFT_BUTTONS)
	_right_rect = _click_rect(RrsAssets.MIRROR_RIGHT_BUTTONS)
	helper_rect = composition.row_rect(composition.find_row(RrsAssets.MIRROR_HELPER))
	rest_rect = composition.region(RrsAssets.MIRROR_REST_REGION)
	sentence = _screen.add_actor(TlcActor.new(), RrsAssets.MIRROR_TEXT_LAYER)
	left_button.held.connect(_on_button_held.bind(true))
	right_button.held.connect(_on_button_held.bind(false))
	helper.show_event(HELPER_CLOSED)

func _hide_sentence() -> void:
	panel.hide_actor()
	sentence.hide_actor()

func _row_among(lookup_numbers: Array) -> int:
	for row_index in composition.rows.size():
		if int(composition.rows[row_index].lookup_number) in lookup_numbers:
			return row_index
	return -1

func _click_rect(lookup_numbers: Array) -> Rect2i:
	for row_index in composition.rows.size():
		var row: Dictionary = composition.rows[row_index]
		if row.kind == REGION_KIND and int(row.lookup_number) in lookup_numbers:
			return composition.row_rect(row_index)
	return Rect2i()

func _on_button_held(left: bool) -> void:
	if _pressed != (left_button if left else right_button):
		return
	_pressed = null
	press_finished.emit(left)
