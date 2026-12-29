class_name TlcHeldControls
extends RefCounted

signal pressed(name: String)
signal released(name: String)

var _controls: Dictionary = {}
var _keys_down: Dictionary = {}
var _fingers: Dictionary = {}
var _held: Dictionary = {}
var _mouse_down = false
var _mouse_point = Vector2.ZERO
var _mouse_captured = false
var _stick: TlcTouchStick = null

func set_stick(stick: TlcTouchStick) -> void:
	_stick = stick
	_update()

func add(control_name: String, keys: Array, rect: Rect2i = Rect2i()) -> void:
	_controls[control_name] = {"keys": keys.duplicate(), "rect": rect}
	_update()

func set_rect(control_name: String, rect: Rect2i) -> void:
	if not _controls.has(control_name):
		return
	_controls[control_name].rect = rect
	_update()

func remove(control_name: String) -> void:
	_controls.erase(control_name)
	_update()

func clear() -> void:
	release_all()
	_controls.clear()

func is_held(control_name: String) -> bool:
	return _held.has(control_name)

func control_at(point: Vector2) -> String:
	for control_name in _controls:
		if Rect2(_controls[control_name].rect).has_point(point):
			return control_name
	return ""

func press_key(keycode: Key) -> void:
	_keys_down[keycode] = true
	_update()

func release_key(keycode: Key) -> void:
	_keys_down.erase(keycode)
	_update()

func release_all() -> void:
	_keys_down.clear()
	_fingers.clear()
	_mouse_down = false
	_mouse_captured = false
	if _stick != null:
		_stick.reset()
	_update()

func handle_pointer(event: InputEvent) -> bool:
	if event is InputEventScreenTouch:
		return _handle_touch(event)
	if event is InputEventScreenDrag:
		return _handle_drag(event)
	if event is InputEventMouse:
		return _handle_mouse(event)
	return false

func _handle_touch(event: InputEventScreenTouch) -> bool:
	var on_control = _is_on_control(event.position)
	if event.pressed and not event.canceled:
		_fingers[event.index] = event.position
		if _stick != null and not on_control:
			_stick.press(event.index, event.position)
	else:
		_fingers.erase(event.index)
		if _stick != null:
			_stick.release(event.index)
	_update()
	return on_control

func _handle_drag(event: InputEventScreenDrag) -> bool:
	if not _fingers.has(event.index):
		return false
	_fingers[event.index] = event.position
	if _stick != null:
		_stick.drag(event.index, event.position)
	var on_control = _is_on_control(event.position)
	_update()
	return on_control

func _handle_mouse(event: InputEventMouse) -> bool:
	var captured = _mouse_captured
	if event is InputEventMouseButton:
		if event.button_index != MOUSE_BUTTON_LEFT:
			return false
		if event.pressed:
			captured = _is_on_control(event.position)
			_mouse_captured = captured
		else:
			_mouse_captured = false
		if event.device != InputEvent.DEVICE_ID_EMULATION:
			_mouse_down = event.pressed
			_mouse_point = event.position
			_steer_with_mouse(event.pressed and not captured)
			_update()
	elif event is InputEventMouseMotion and _mouse_down and event.device != InputEvent.DEVICE_ID_EMULATION:
		_mouse_point = event.position
		if _stick != null:
			_stick.drag(TlcTouchStick.MOUSE_FINGER, _mouse_point)
		_update()
	return captured

func _steer_with_mouse(starts: bool) -> void:
	if _stick == null:
		return
	if starts:
		_stick.press(TlcTouchStick.MOUSE_FINGER, _mouse_point)
	else:
		_stick.release(TlcTouchStick.MOUSE_FINGER)

func _is_on_control(point: Vector2) -> bool:
	return control_at(point) != ""

func _is_down(control_name: String) -> bool:
	if _stick != null and _stick.holds(control_name):
		return true
	var control: Dictionary = _controls[control_name]
	for keycode in control.keys:
		if _keys_down.has(keycode):
			return true
	var rect = Rect2(control.rect)
	if _mouse_down and rect.has_point(_mouse_point):
		return true
	for point in _fingers.values():
		if rect.has_point(point):
			return true
	return false

func _update() -> void:
	for control_name in _held.keys():
		if _held.has(control_name) and not (_controls.has(control_name) and _is_down(control_name)):
			_held.erase(control_name)
			released.emit(control_name)
	for control_name in _controls.keys():
		if not _held.has(control_name) and _controls.has(control_name) and _is_down(control_name):
			_held[control_name] = true
			pressed.emit(control_name)
