class_name RrfOptionsButtons
extends RefCounted

const PRESSED_OFFSET = 1

var pressed_name = ""
var _screen: RrfScreen = null
var _entries: Dictionary = {}

static func create(screen: RrfScreen) -> RrfOptionsButtons:
	var buttons = RrfOptionsButtons.new()
	buttons._screen = screen
	return buttons

func add(spot_name: String, sheet_key: String, rest_frame: int) -> void:
	var actor = _screen.create_placed_actor(sheet_key, RrfAssets.OPTIONS_BUTTON_LAYER, Vector2i.ZERO)
	actor.show_frame(0, rest_frame)
	_screen.add_hotspot_for_actor_frame(spot_name, actor, 0, rest_frame)
	_entries[spot_name] = {"actor": actor, "canvas": null, "sheet": actor.sheet, "frame": rest_frame}

func add_above_widgets(spot_name: String, sheet_key: String, rest_frame: int) -> void:
	var sheet = _screen.stage.pack.sheet(sheet_key)
	var canvas = TlcIndexedCanvas.new()
	var entry = {"actor": null, "canvas": canvas, "sheet": sheet, "frame": rest_frame}
	_screen.add_widget(canvas)
	_entries[spot_name] = entry
	_show(entry, rest_frame)
	_screen.hotspots.add_rect(spot_name, Rect2i(Vector2i(canvas.position), canvas.canvas_size))

func names() -> Array:
	return _entries.keys()

func has(spot_name: String) -> bool:
	return _entries.has(spot_name)

func shown_frame(spot_name: String) -> int:
	var frame: int = _entries[spot_name].frame
	return frame + PRESSED_OFFSET if spot_name == pressed_name else frame

func press(spot_name: String) -> void:
	pressed_name = spot_name
	_show(_entries[spot_name], _entries[spot_name].frame + PRESSED_OFFSET)

func release() -> void:
	if _entries.has(pressed_name):
		_show(_entries[pressed_name], _entries[pressed_name].frame)
	pressed_name = ""

func clear() -> void:
	for entry in _entries.values():
		if entry.actor != null:
			_screen.release_actor(entry.actor)
		else:
			_screen.release_widget(entry.canvas)
	_entries.clear()
	pressed_name = ""

func _show(entry: Dictionary, frame: int) -> void:
	if entry.actor != null:
		entry.actor.show_frame(0, frame)
		return
	var event = entry.sheet.frame_front_cel(0, frame)
	entry.canvas.load_from_sheet_cel(entry.sheet, event.code)
	entry.canvas.position = Vector2(event.offset_x, event.offset_y)
