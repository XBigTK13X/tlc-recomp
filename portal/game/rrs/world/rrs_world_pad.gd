class_name RrsWorldPad
extends RefCounted

const LEFT = "left"
const RIGHT = "right"
const UP = "up"
const DOWN = "down"
const KEYS = {LEFT: [KEY_LEFT], RIGHT: [KEY_RIGHT], UP: [KEY_UP], DOWN: [KEY_DOWN]}
const RECTS = {LEFT: Rect2i(50, 424, 52, 48), RIGHT: Rect2i(106, 424, 52, 48), DOWN: Rect2i(524, 424, 52, 48), UP: Rect2i(580, 424, 52, 48)}
const DIRECTIONS = {LEFT: Vector2i(-1, 0), RIGHT: Vector2i(1, 0), UP: Vector2i(0, -1), DOWN: Vector2i(0, 1)}
const FACE_INK = 255
const EDGE_INK = 0
const ARROW_ROWS = 12

static func add_to(screen: RrsScreen, shows_buttons: bool, control_names: Array = KEYS.keys()) -> void:
	for control_name in control_names:
		screen.held_controls.add(control_name, KEYS[control_name], RECTS[control_name] if shows_buttons else Rect2i())
		if shows_buttons:
			screen.pad_buttons.append(screen.add_widget(_button(control_name)))

static func _button(control_name: String) -> Node2D:
	var rect: Rect2i = RECTS[control_name]
	var button = Node2D.new()
	button.name = control_name
	button.use_parent_material = true
	button.add_child(TlcInkRect.create(rect, FACE_INK, true))
	button.add_child(TlcInkRect.create(rect, EDGE_INK, false))
	var direction: Vector2i = DIRECTIONS[control_name]
	var across = Vector2i(absi(direction.y), absi(direction.x))
	var center = rect.position + rect.size / 2
	for ii in ARROW_ROWS:
		var middle = center + direction * (ARROW_ROWS / 2 - ii)
		var corner = middle - across * ii
		button.add_child(TlcInkRect.create(Rect2i(corner, Vector2i.ONE + across * ii * 2), EDGE_INK, true))
	return button
