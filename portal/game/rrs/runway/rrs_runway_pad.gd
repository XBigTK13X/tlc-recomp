class_name RrsRunwayPad
extends RefCounted

const BUTTONS = [RrsWorldPad.LEFT, RrsWorldPad.RIGHT, RrsWorldPad.UP]
const JUMP_KEYS = [KEY_UP, KEY_SPACE]

static func rebuild(screen: RrsScreen, shown: bool) -> void:
	for button in screen.pad_buttons:
		if is_instance_valid(button):
			button.queue_free()
	screen.pad_buttons.clear()
	RrsWorldPad.add_to(screen, shown, BUTTONS)
	screen.held_controls.add(RrsWorldPad.UP, JUMP_KEYS, RrsWorldPad.RECTS[RrsWorldPad.UP] if shown else Rect2i())
