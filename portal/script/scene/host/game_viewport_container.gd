extends SubViewportContainer

const PORTAL_KEYS = [KEY_F10, KEY_F11]

var keys_blocked = false

func _propagate_input_event(event: InputEvent) -> bool:
	if event is InputEventKey:
		if keys_blocked:
			return false
		return not (PORTAL_KEYS.has(event.keycode) or PORTAL_KEYS.has(event.physical_keycode))
	return true
