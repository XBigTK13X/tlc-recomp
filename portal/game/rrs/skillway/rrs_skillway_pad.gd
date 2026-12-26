class_name RrsSkillwayPad
extends RefCounted

const BAR_INSET = 10
const BAR_HEIGHT = 6

static func rebuild(screen: RrsScreen, reach_name: String, shown: bool) -> void:
	for button in screen.pad_buttons:
		if is_instance_valid(button):
			button.queue_free()
	screen.pad_buttons.clear()
	RrsWorldPad.add_to(screen, shown)
	screen.held_controls.add(reach_name, [KEY_SPACE], RrsAssets.SKILLWAY_REACH_BUTTON if shown else Rect2i())
	if shown:
		screen.pad_buttons.append(screen.add_widget(_button()))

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
