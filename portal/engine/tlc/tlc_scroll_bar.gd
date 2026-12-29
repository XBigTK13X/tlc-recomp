class_name TlcScrollBar
extends Node2D

signal value_changed(value: int)

class Arrow:
	extends TlcInkRect

	var points_up = true

	func covers(image_x: int, image_y: int) -> bool:
		var row = image_y if points_up else rect.size.y - 1 - image_y
		var middle = rect.size.x >> 1
		return image_x >= middle - row and image_x < middle + row

const THUMB_HEIGHT = 8
const HIT_MARGIN = 10
const REST_MARGIN = 12

var rect = Rect2i()
var ink = 0
var track_ink = 0
var disabled_ink = 0
var page_step = 1
var maximum = 0
var value = 0
var held = false
var dragging = false
var track: TlcInkRect = null
var up_arrow: Arrow = null
var down_arrow: Arrow = null
var thumb: TlcInkRect = null
var _pointer = Vector2i.ZERO
var _grab_offset = 0
var _drag_top = 0
var _page_direction = 0

static func create(bar_rect: Rect2i, bar_ink: int, background_ink: int, inactive_ink: int, page: int) -> TlcScrollBar:
	var bar = TlcScrollBar.new()
	bar.rect = bar_rect
	bar.ink = bar_ink
	bar.track_ink = background_ink
	bar.disabled_ink = inactive_ink
	bar.page_step = page
	bar._build()
	return bar

func set_range(range_maximum: int) -> void:
	maximum = maxi(range_maximum, 0)
	value = mini(value, maximum)
	if maximum == 0:
		dragging = false
	_refresh()

func set_value(row: int) -> void:
	value = clampi(row, 0, maximum)
	_refresh()

func handle_input(event: InputEvent) -> bool:
	if event is InputEventMouseButton:
		if event.button_index != MOUSE_BUTTON_LEFT:
			return false
		if event.pressed:
			return _press(Vector2i(event.position.floor()))
		return _release()
	if event is InputEventMouseMotion and held:
		if event.button_mask & MOUSE_BUTTON_MASK_LEFT == 0:
			return _release()
		_move(Vector2i(event.position.floor()))
		return true
	return false

func tick() -> void:
	if held and not dragging and rect.has_point(_pointer):
		_act()

func covers(point: Vector2i) -> bool:
	return maximum > 0 and rect.has_point(point)

func cancel() -> void:
	_release()

func thumb_rect() -> Rect2i:
	if maximum == 0:
		return Rect2i()
	if dragging:
		return Rect2i(rect.position.x + 1, _drag_top, rect.size.x - 2, THUMB_HEIGHT)
	var travel = (rect.size.y - rect.size.x - REST_MARGIN) * value / maximum
	return Rect2i(rect.position.x + 2, rect.position.y + _half() + 2 + travel, rect.size.x - 3, THUMB_HEIGHT)

func _press(point: Vector2i) -> bool:
	if not rect.has_point(point):
		return false
	held = true
	dragging = false
	_page_direction = 0
	_pointer = point
	_act()
	return true

func _release() -> bool:
	if not held:
		return false
	held = false
	_end_drag()
	return true

func _move(point: Vector2i) -> void:
	_pointer = point
	if not dragging:
		return
	if point.x < rect.position.x or point.x >= rect.end.x:
		_end_drag()
		return
	_drag_top = clampi(point.y - _grab_offset, _first_top(), rect.end.y - _half() - THUMB_HEIGHT - 1)
	_refresh()

func _act() -> void:
	if maximum == 0:
		return
	var half = _half()
	if _pointer.y < rect.position.y + half + 2:
		_change(value - 1)
		return
	if _pointer.y > rect.end.y - half - 2:
		_change(value + 1)
		return
	var thumb_top = _first_top() + _hit_span() * value / maximum
	if _pointer.y < thumb_top:
		if _page_direction != -1:
			_page_direction = 1
			_change(value - page_step)
	elif _pointer.y < thumb_top + THUMB_HEIGHT:
		_page_direction = 0
		_grab_offset = _pointer.y - thumb_top
		_drag_top = thumb_top
		dragging = true
		_refresh()
	elif _page_direction != 1:
		_page_direction = -1
		_change(value + page_step)

func _end_drag() -> void:
	if not dragging:
		return
	dragging = false
	var span = _hit_span()
	_change(((_drag_top - _first_top()) * maximum + span / 2) / span)

func _change(row: int) -> void:
	var previous = value
	set_value(row)
	if value != previous:
		value_changed.emit(value)

func _half() -> int:
	return rect.size.x >> 1

func _first_top() -> int:
	return rect.position.y + _half() + 1

func _hit_span() -> int:
	return rect.size.y - rect.size.x - HIT_MARGIN

func _build() -> void:
	name = "ScrollBar"
	use_parent_material = true
	track = TlcInkRect.create(rect, track_ink, true)
	up_arrow = _arrow(rect.position.y, true)
	down_arrow = _arrow(rect.end.y - _half(), false)
	thumb = TlcInkRect.create(Rect2i(), ink, true)
	for part in [track, up_arrow, down_arrow, thumb]:
		add_child(part)
	_refresh()

func _arrow(top: int, points_up: bool) -> Arrow:
	var arrow = Arrow.new()
	arrow.points_up = points_up
	arrow.rect = Rect2i(rect.position.x, top, rect.size.x, _half())
	return arrow

func _refresh() -> void:
	var arrow_ink = ink if maximum > 0 else disabled_ink
	for arrow in [up_arrow, down_arrow]:
		arrow.ink = arrow_ink
		arrow.refresh()
	thumb.place(thumb_rect())
