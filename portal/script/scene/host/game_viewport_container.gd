extends SubViewportContainer

const PORTAL_KEYS = [KEY_F11]

func _propagate_input_event(event: InputEvent) -> bool:
	if event is InputEventKey:
		return not (PORTAL_KEYS.has(event.keycode) or PORTAL_KEYS.has(event.physical_keycode))
	return true
