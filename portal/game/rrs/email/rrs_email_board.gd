class_name RrsEmailBoard
extends RefCounted

signal button_rested(button: String)

const LEFT_TURN = "left_turn"
const RIGHT_TURN = "right_turn"
const PRINT = "print"
const SEND = "send"
const LEAVE = "leave"
const HELP = "help"
const BUTTONS = {
	LEFT_TURN: RrsAssets.EMAIL_LEFT_BUTTON,
	RIGHT_TURN: RrsAssets.EMAIL_RIGHT_BUTTON,
	PRINT: RrsAssets.EMAIL_PRINT,
	SEND: RrsAssets.EMAIL_SEND,
	LEAVE: RrsAssets.EMAIL_LEAVE,
	HELP: RrsAssets.EMAIL_HELP,
}
const TARGET_NONE = ""
const TARGET_BUTTON = "button"
const TARGET_TRAY = "tray"
const TARGET_BLANK = "blank"
const TARGET_HELPER = "helper"
const SHOWN_EVENT = 1
const BLANK_DROP = Vector2i(0, 13)
const BLANK_SIZE = Vector2i(52, 55)
const AIM_OFFSET = Vector2i(27, 24)

var composition: RrsComposition = null
var letter_text: TlcActor = null
var _screen: RrsScreen = null
var _letter: RrsEmailLetter = null
var _buttons: Dictionary = {}
var _trays: Dictionary = {}
var _tray_rows: Dictionary = {}
var _tile_keys: Dictionary = {}
var _blanks: Array[TlcActor] = []
var _blank_corners: Array[Vector2i] = []

static func create(screen: RrsScreen, level_row: Dictionary, letter: RrsEmailLetter) -> RrsEmailBoard:
	var board = RrsEmailBoard.new()
	board._screen = screen
	board._letter = letter
	board._build(level_row)
	return board

func button_actor(button: String) -> TlcActor:
	return _buttons[button]

func tray_actor(side: String) -> TlcActor:
	return _trays[side]

func blank_actor(blank: int) -> TlcActor:
	return _blanks[blank]

func tile_key(side: String) -> String:
	return _tile_keys[side]

func button_rect(button: String) -> Rect2i:
	return composition.row_rect(composition.find_row(BUTTONS[button]))

func tray_rect(side: String) -> Rect2i:
	return composition.row_rect(_tray_rows[side])

func blank_corner(blank: int) -> Vector2i:
	return _blank_corners[blank]

func blank_rect(blank: int) -> Rect2i:
	return Rect2i(_blank_corners[blank], BLANK_SIZE)

func nearest_blank(point: Vector2i) -> int:
	return RrsEmailRules.nearest_blank(point, _blank_corners.map(func(corner): return corner + AIM_OFFSET))

func press(button: String) -> void:
	var actor = button_actor(button)
	actor.show_event(SHOWN_EVENT)
	actor.resume()

func refresh_tray(side: String) -> void:
	tray_actor(side).show_event(_letter.event_of(side))

func refresh_blank(blank: int) -> void:
	blank_actor(blank).show_event(_letter.blanks[blank])

func set_blank_visible(blank: int, shown: bool) -> void:
	blank_actor(blank).visible = shown

func target_at(point: Vector2i) -> Dictionary:
	for button: String in BUTTONS:
		if button_rect(button).has_point(point):
			return {"kind": TARGET_BUTTON, "value": button}
	for side: String in RrsEmailLetter.SIDES:
		if tray_rect(side).has_point(point):
			return {"kind": TARGET_TRAY, "value": side}
	for ii in _blanks.size():
		if blank_rect(ii).has_point(point):
			return {"kind": TARGET_BLANK, "value": ii}
	if composition.region(RrsAssets.EMAIL_HELPER_REGION).has_point(point):
		return {"kind": TARGET_HELPER, "value": null}
	return {"kind": TARGET_NONE, "value": null}

func _build(level_row: Dictionary) -> void:
	composition = _screen.composition(str(level_row[RrsAssets.EMAIL_FIELD_COMPOSITION]))
	composition.build(_screen)
	for button: String in BUTTONS:
		_buttons[button] = composition.actor(BUTTONS[button])
		_buttons[button].show_event(SHOWN_EVENT)
		_buttons[button].held.connect(_on_button_held.bind(button))
	for number in RrsAssets.EMAIL_LABELS:
		var label = composition.actor(number)
		if label != null:
			label.show_event(SHOWN_EVENT)
	for ii in RrsEmailLetter.SIDES.size():
		var side: String = RrsEmailLetter.SIDES[ii]
		var tray: Dictionary = level_row[RrsAssets.EMAIL_FIELD_TRAYS][ii]
		_tray_rows[side] = composition.find_row(int(str(tray[RrsAssets.EMAIL_FIELD_SHEET]).get_slice(":", 1)))
		_trays[side] = composition.row_actor(_tray_rows[side])
		_tile_keys[side] = str(tray[RrsAssets.EMAIL_FIELD_TILE_SHEET])
		refresh_tray(side)
	_build_text(level_row)
	_build_blanks()

func _build_text(level_row: Dictionary) -> void:
	var font = _screen.stage.pack.font(RrsAssets.EMAIL_TEXT_FONT)
	var layout = _screen.module.text_layout(str(level_row[RrsAssets.EMAIL_FIELD_TEXT]))
	var section = int(level_row[RrsAssets.EMAIL_FIELD_SECTION])
	var drawn = RrsTextLayout.create(font, layout, section, 0, RrsAssets.EMAIL_TEXT_INK, RrsAssets.EMAIL_TEXT_INK)
	letter_text = _screen.add_actor(TlcActor.new(), RrsAssets.EMAIL_TEXT_LAYER)
	letter_text.load_sheet(drawn.create_sheet())
	letter_text.set_base_position(drawn.origin)
	letter_text.show_event(0)
	for rectangle in drawn.hot_rectangles:
		_blank_corners.append(rectangle.position + BLANK_DROP)

func _build_blanks() -> void:
	for ii in RrsEmailLetter.BLANK_COUNT:
		var actor = composition.row_actor(RrsAssets.EMAIL_FIRST_BLANK_ROW + ii)
		actor.layer = _screen.layer_base + RrsAssets.EMAIL_BLANK_LAYER
		_blanks.append(actor)
		refresh_blank(ii)
		actor.place_corner(_blank_corners[ii])

func _on_button_held(button: String) -> void:
	button_actor(button).show_event(SHOWN_EVENT)
	button_rested.emit(button)
