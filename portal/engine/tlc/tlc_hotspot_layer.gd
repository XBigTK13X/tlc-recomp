class_name TlcHotspotLayer
extends RefCounted

signal activated(name: String)
signal released(name: String)
signal entered(name: String)
signal left(name: String)

var any_button = false

var buffers_click_while_locked = false
var input_locked = false:
	set(value):
		input_locked = value
		if not input_locked:
			_release_buffered_click()
var _spots: Array[Dictionary] = []
var _key_bindings: Dictionary = {}
var _buffered_name = ""
var _pressed_name = ""
var _pressed_button = 0
var _hover_name = ""

func add_rect(spot_name: String, rect: Rect2i) -> void:
	_spots.append({"name": spot_name, "rect": rect, "actor": null, "enabled": true})

func set_rect(spot_name: String, rect: Rect2i) -> void:
	for spot in _spots:
		if spot.name == spot_name:
			spot.rect = rect

func spot_rect(spot_name: String) -> Rect2i:
	for spot in _spots:
		if spot.name == spot_name:
			return spot.rect
	return Rect2i()

func covers(spot_name: String, area: Rect2i) -> bool:
	return _spots.any(func(spot): return spot.name == spot_name and not spot.has("test") and spot.rect.encloses(area))

func add_predicate(spot_name: String, rect: Rect2i, test: Callable) -> void:
	_spots.append({"name": spot_name, "rect": rect, "actor": null, "enabled": true, "test": test})

func hover_name() -> String:
	return _hover_name

func add_actor_bounds(spot_name: String, actor: TlcActor) -> void:
	_spots.append({"name": spot_name, "rect": Rect2i(), "actor": actor, "enabled": true})

func remove(spot_name: String) -> void:
	for ii in range(_spots.size() - 1, -1, -1):
		if _spots[ii].name == spot_name:
			_spots.remove_at(ii)
	for keycode in _key_bindings.keys():
		if _key_bindings[keycode] == spot_name:
			_key_bindings.erase(keycode)

func clear() -> void:
	_spots.clear()
	_key_bindings.clear()
	_buffered_name = ""
	_pressed_name = ""
	_hover_name = ""

func order_by(depth_of: Callable) -> void:
	_spots.sort_custom(func(back, front): return depth_of.call(back.name) < depth_of.call(front.name))

func has_spot(spot_name: String) -> bool:
	for spot in _spots:
		if spot.name == spot_name:
			return true
	return false

func set_enabled(spot_name: String, enabled: bool) -> void:
	for spot in _spots:
		if spot.name == spot_name:
			spot.enabled = enabled

func is_enabled(spot_name: String) -> bool:
	for spot in _spots:
		if spot.name == spot_name:
			return spot.enabled
	return false

func bind_key(keycode: Key, spot_name: String) -> void:
	_key_bindings[keycode] = spot_name

func unbind_key(keycode: Key) -> void:
	_key_bindings.erase(keycode)

func buffered_click() -> String:
	return _buffered_name

func discard_buffered_click() -> void:
	_buffered_name = ""

func spot_at(point: Vector2) -> String:
	for ii in range(_spots.size() - 1, -1, -1):
		var spot = _spots[ii]
		if spot.enabled and _spot_hit(spot, Vector2i(point.floor())):
			return spot.name
	return ""

func handle_input(event: InputEvent) -> bool:
	if event is InputEventMouseButton:
		if event.pressed:
			if _accepts_button(event.button_index):
				_pressed_button = event.button_index
				return click(event.position)
			return false
		if event.button_index == _pressed_button and _pressed_name != "":
			var released_name = _pressed_name
			_pressed_name = ""
			_pressed_button = 0
			released.emit(released_name)
		return false
	if event is InputEventMouseMotion:
		update_hover(event.position)
		return false
	if event is InputEventKey and event.pressed and not event.echo:
		return press_key(event.keycode)
	return false

func update_hover(point: Vector2) -> void:
	var spot_name = spot_at(point)
	if spot_name == _hover_name:
		return
	var previous = _hover_name
	_hover_name = spot_name
	if previous != "":
		left.emit(previous)
	if spot_name != "":
		entered.emit(spot_name)

func click(point: Vector2) -> bool:
	var spot_name = spot_at(point)
	if spot_name == "":
		return false
	if input_locked:
		if buffers_click_while_locked and _buffered_name == "":
			_buffered_name = spot_name
		return true
	_pressed_name = spot_name
	activated.emit(spot_name)
	return true

func press_key(keycode: Key) -> bool:
	if not _key_bindings.has(keycode):
		return false
	var spot_name: String = _key_bindings[keycode]
	if input_locked:
		return true
	if not has_spot(spot_name) or is_enabled(spot_name):
		activated.emit(spot_name)
	return true

func _accepts_button(button_index: MouseButton) -> bool:
	if button_index == MOUSE_BUTTON_LEFT:
		return true
	return any_button and button_index == MOUSE_BUTTON_RIGHT

func _spot_hit(spot: Dictionary, point: Vector2i) -> bool:
	if not _spot_bounds(spot).has_point(point):
		return false
	var test: Callable = spot.get("test", Callable())
	return not test.is_valid() or bool(test.call(point))

func _release_buffered_click() -> void:
	if _buffered_name == "":
		return
	var spot_name = _buffered_name
	_buffered_name = ""
	if is_enabled(spot_name):
		activated.emit(spot_name)

func _spot_bounds(spot: Dictionary) -> Rect2i:
	var actor: TlcActor = spot.actor
	if actor == null:
		return spot.rect
	if not is_instance_valid(actor) or not actor.is_active() or actor.sheet == null:
		return Rect2i()
	var bounds = Rect2i()
	for drawn in actor.drawn_cels:
		var cel_rect = Rect2i(drawn.position, actor.sheet.cel_size(drawn.cel))
		bounds = cel_rect if bounds.size == Vector2i.ZERO else bounds.merge(cel_rect)
	return bounds
