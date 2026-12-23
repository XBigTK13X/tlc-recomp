class_name RrfMovieInput
extends RefCounted

const SKIP_BUTTONS = [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]

static func skips_with_key(event: InputEventKey) -> bool:
	if event.echo or event.ctrl_pressed:
		return false
	if event.keycode == KEY_ESCAPE:
		return true
	return (event.unicode >= KEY_SPACE and event.unicode <= KEY_ASCIITILDE) or (event.keycode >= KEY_SPACE and event.keycode <= KEY_ASCIITILDE)

static func skips_with_pointer(event: InputEventMouse) -> bool:
	var button = event as InputEventMouseButton
	return button != null and button.pressed and SKIP_BUTTONS.has(button.button_index)
