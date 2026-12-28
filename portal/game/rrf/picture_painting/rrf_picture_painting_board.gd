class_name RrfPicturePaintingBoard
extends RefCounted

const TRACK = 0
const REST_FRAME = 0
const PRESSED_FRAME = 1
const NO_SLOT = -1
const ARROW_STEPS = [-1, 1]
const PRESS_TICKS = 2
const PROGRESS_SPOT = "progress"
const WINDOW_SPOT = "window"
const RACK_SPOT = "rack"
const CANVAS_SPOT = "canvas"
const PIERRE_SPOT = "pierre"
const EXIT_SPOT = "exit"
const TOOL_SPOT = "tool_"
const COLOR_SPOT = "color_"
const SLOT_SPOT = "slot_"
const ARROW_SPOT = "arrow_"

var rack_actor: TlcActor = null
var window_actor: TlcActor = null
var mark_actor: TlcActor = null
var tool_actors: Array[TlcActor] = []
var slot_actors: Array[TlcActor] = []
var lit_actors: Array[TlcActor] = []
var color_actors: Array[TlcActor] = []
var raised_actors: Array[TlcActor] = []
var arrow_actors: Array[TlcActor] = []
var lit_slot = NO_SLOT
var _screen: RrfScreen = null
var _rules: RrfPicturePaintingRules = null
var _arrow_ticks: Array[int] = [0, 0]

static func create(screen: RrfScreen, rules: RrfPicturePaintingRules) -> RrfPicturePaintingBoard:
	var board = RrfPicturePaintingBoard.new()
	board._screen = screen
	board._rules = rules
	board._build()
	return board

func show_all() -> void:
	show_stamp()
	show_tools()
	show_colors()
	light(NO_SLOT)
	show_mark()

func show_stamp() -> void:
	window_actor.show_frame(TRACK, _rules.stamp())

func show_tools() -> void:
	for ii in tool_actors.size():
		if _rules.held() == ii:
			tool_actors[ii].hide_actor()
			tool_actors[ii].apply_pending_erase()
		else:
			tool_actors[ii].show_frame(TRACK, REST_FRAME)

func show_colors() -> void:
	for ii in RrfPicturePaintingRules.COLOR_COUNT:
		_show_one(raised_actors[ii], color_actors[ii], ii, ii == _rules.color())

func show_mark() -> void:
	mark_actor.show_frame(TRACK, _rules.slot())

func light(slot: int) -> void:
	lit_slot = NO_SLOT if slot == _rules.slot() else slot
	for ii in RrfPicturePaintingRules.SLOT_COUNT:
		_show_one(lit_actors[ii], slot_actors[ii], ii, ii == lit_slot)

func show_slot(slot: int) -> void:
	for ii in RrfPicturePaintingRules.SLOT_COUNT:
		_show_one(lit_actors[ii], slot_actors[ii], ii, ii == slot)
	if slot == _rules.slot():
		mark_actor.hide_actor()
		mark_actor.apply_pending_erase()
	else:
		show_mark()

func show_tool(tool_number: int) -> void:
	for ii in tool_actors.size():
		tool_actors[ii].show_frame(TRACK, PRESSED_FRAME if ii == tool_number else REST_FRAME)

func show_raised(color: int) -> void:
	for ii in RrfPicturePaintingRules.COLOR_COUNT:
		_show_one(raised_actors[ii], color_actors[ii], ii, ii == color)

func show_arrow_frames(back_frame: int, on_frame: int) -> void:
	arrow_actors[0].show_frame(TRACK, back_frame)
	arrow_actors[1].show_frame(TRACK, on_frame)

func rest_arrows() -> void:
	_arrow_ticks.fill(0)
	show_arrow_frames(REST_FRAME, REST_FRAME)

func press_arrow(arrow: int) -> bool:
	if _rules.held() == RrfPicturePaintingRules.STAMP or _arrow_ticks[arrow] == PRESS_TICKS:
		return false
	if not _rules.turn_stamp(ARROW_STEPS[arrow]):
		return false
	_arrow_ticks[arrow] = PRESS_TICKS
	arrow_actors[arrow].show_frame(TRACK, PRESSED_FRAME)
	show_stamp()
	return true

func step_arrows() -> void:
	for arrow in arrow_actors.size():
		if _arrow_ticks[arrow] == 0:
			continue
		_arrow_ticks[arrow] -= 1
		if _arrow_ticks[arrow] == 0:
			arrow_actors[arrow].show_frame(TRACK, REST_FRAME)

func add_regions(hotspots: TlcHotspotLayer) -> void:
	_add_fixed(hotspots, EXIT_SPOT)
	_add_fixed(hotspots, PIERRE_SPOT)
	_add_fixed(hotspots, CANVAS_SPOT)
	_add_fixed(hotspots, RACK_SPOT)
	_add_fixed(hotspots, WINDOW_SPOT)
	for ii in arrow_actors.size():
		hotspots.add_rect(ARROW_SPOT + str(ii), _frame_rect(arrow_actors[ii].sheet, REST_FRAME))
	for ii in slot_actors.size():
		hotspots.add_rect(SLOT_SPOT + str(ii), _frame_rect(slot_actors[ii].sheet, ii))
	for ii in color_actors.size():
		hotspots.add_rect(COLOR_SPOT + str(ii), _frame_rect(color_actors[ii].sheet, ii))
	for ii in tool_actors.size():
		hotspots.add_rect(TOOL_SPOT + str(ii), _frame_rect(tool_actors[ii].sheet, REST_FRAME))
	_add_fixed(hotspots, PROGRESS_SPOT)

func cursor_of(spot: String) -> int:
	if spot == COLOR_SPOT + str(_rules.color()) or spot == SLOT_SPOT + str(_rules.slot()):
		return RrfAssets.CursorNumber.ARROW
	if spot.begins_with(TOOL_SPOT) or spot.begins_with(COLOR_SPOT) or spot.begins_with(SLOT_SPOT) or spot.begins_with(ARROW_SPOT):
		return RrfAssets.CursorNumber.POINTING
	for region in RrfAssets.PICTURE_PAINTING_REGIONS:
		if region.spot == spot:
			return region.cursor
	return RrfAssets.CursorNumber.ARROW

static func number_of(spot: String, prefix: String) -> int:
	return int(spot.trim_prefix(prefix)) if spot.begins_with(prefix) else -1

func _build() -> void:
	window_actor = _actor(RrfAssets.PICTURE_PAINTING_WINDOW_SHEET, RrfAssets.PICTURE_PAINTING_WINDOW_LAYER)
	window_actor.set_base_position(RrfAssets.PICTURE_PAINTING_WINDOW_POSITION)
	rack_actor = _actor(RrfAssets.PICTURE_PAINTING_RACK_SHEET, RrfAssets.PICTURE_PAINTING_RACK_LAYER)
	rack_actor.show_frame(TRACK, REST_FRAME)
	for ii in RrfPicturePaintingRules.SLOT_COUNT:
		slot_actors.append(_actor(RrfAssets.PICTURE_PAINTING_SLOT_SHEET, RrfAssets.PICTURE_PAINTING_BUTTON_LAYER))
		lit_actors.append(_actor(RrfAssets.PICTURE_PAINTING_SLOT_LIT_SHEET, RrfAssets.PICTURE_PAINTING_BUTTON_LAYER))
	for ii in RrfPicturePaintingRules.COLOR_COUNT:
		color_actors.append(_actor(RrfAssets.PICTURE_PAINTING_COLOR_SHEET, RrfAssets.PICTURE_PAINTING_BUTTON_LAYER))
		raised_actors.append(_actor(RrfAssets.PICTURE_PAINTING_COLOR_RAISED_SHEET, RrfAssets.PICTURE_PAINTING_BUTTON_LAYER))
	for sheet_key in RrfAssets.PICTURE_PAINTING_ARROW_SHEETS:
		var arrow = _actor(sheet_key, RrfAssets.PICTURE_PAINTING_BUTTON_LAYER)
		arrow.show_frame(TRACK, REST_FRAME)
		arrow_actors.append(arrow)
	mark_actor = _actor(RrfAssets.PICTURE_PAINTING_MARK_SHEET, RrfAssets.PICTURE_PAINTING_MARK_LAYER)
	for sheet_key in RrfAssets.PICTURE_PAINTING_TOOL_SHEETS:
		tool_actors.append(_actor(sheet_key, RrfAssets.PICTURE_PAINTING_TOOL_LAYER))

func _actor(sheet_key: String, layer: int) -> TlcActor:
	return _screen.create_actor(sheet_key, layer)

func _show_one(on_actor: TlcActor, off_actor: TlcActor, frame: int, is_on: bool) -> void:
	var shown = on_actor if is_on else off_actor
	var hidden = off_actor if is_on else on_actor
	hidden.hide_actor()
	hidden.apply_pending_erase()
	shown.show_frame(TRACK, frame)

func _frame_rect(sheet: TlcAnimationSheet, frame: int) -> Rect2i:
	var event = sheet.frame_front_cel(TRACK, frame)
	return Rect2i(Vector2i(event.offset_x, event.offset_y), sheet.cel_size(event.code))

func _add_fixed(hotspots: TlcHotspotLayer, spot: String) -> void:
	for region in RrfAssets.PICTURE_PAINTING_REGIONS:
		if region.spot == spot:
			hotspots.add_rect(spot, region.rect)
