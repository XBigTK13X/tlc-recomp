class_name RrsSkillwayPad
extends RefCounted

const BAR_INSET = 14
const BAR_HEIGHT = 8

static func rebuild(screen: RrsScreen, reach_name: String) -> void:
	for button in screen.pad_buttons:
		if is_instance_valid(button):
			button.queue_free()
	screen.pad_buttons.clear()
	RrsWorldPad.add_to(screen, false)
	screen.held_controls.add(reach_name, [KEY_SPACE], RrsAssets.SKILLWAY_REACH_BUTTON)
	var stick = TlcTouchStick.create(RrsAssets.SKILLWAY_STICK_AREA, Vector2(RrsAssets.SKILLWAY_STICK_CENTER), RrsAssets.SKILLWAY_STICK_RADIUS, RrsWorldPad.DIRECTIONS)
	screen.held_controls.set_stick(stick)
	screen.pad_buttons.append(screen.add_widget(RrsSkillwayStickView.create(stick)))
	screen.pad_buttons.append(screen.add_widget(_button()))

static func stick_covers(point: Vector2i) -> bool:
	return Vector2(point - RrsAssets.SKILLWAY_STICK_CENTER).length() <= RrsAssets.SKILLWAY_STICK_RADIUS

static func _button() -> Node2D:
	var rect = RrsAssets.SKILLWAY_REACH_BUTTON
	var button = Node2D.new()
	button.name = "reach"
	button.use_parent_material = true
	button.add_child(TlcInkRect.create(rect, RrsWorldPad.FACE_INK, true))
	button.add_child(TlcInkRect.create(rect, RrsWorldPad.EDGE_INK, false))
	var bar = Rect2i(rect.position + Vector2i(BAR_INSET, (rect.size.y - BAR_HEIGHT) / 2), Vector2i(rect.size.x - BAR_INSET * 2, BAR_HEIGHT))
	button.add_child(TlcInkRect.create(bar, RrsWorldPad.EDGE_INK, true))
	return button
