class_name RrkScreen
extends TlcShellScreen

var module: RrkModule = null
var allows_pop = false
var default_cursor = RrkAssets.CURSOR_HAND
var spot_cursors: Dictionary = {}
var button_faces = RrkButtonFaces.new()

func add_button_face(spot_name: String, player: RrkAnimationPlayer, base_cel: int, hovers: bool = false) -> void:
	button_faces.connect_to(hotspots)
	button_faces.add(spot_name, player, base_cel, hovers)

func set_frozen(frozen: bool) -> void:
	super(frozen)
	button_faces.release()

func shown_cursor() -> String:
	var spot_name = hotspots.hover_name()
	if spot_name == "" or not hotspots.is_enabled(spot_name):
		return RrkAssets.CURSOR_ARROW
	return spot_cursors.get(spot_name, default_cursor)

func session() -> RrkSession:
	return module.session

func words() -> RrkWords:
	return module.words()

func can_open_pop() -> bool:
	return allows_pop and RrkPopRules.can_open(module.session, "campsite")

func can_toggle_options() -> bool:
	return can_open_pop()

func toggle_options() -> void:
	open_pop()

func open_pop() -> void:
	if can_open_pop():
		module.show_screen("pop")

func on_key_event(event: InputEventKey) -> bool:
	if event.ctrl_pressed and event.keycode == KEY_P and allows_pop:
		open_pop()
		return true
	return false
