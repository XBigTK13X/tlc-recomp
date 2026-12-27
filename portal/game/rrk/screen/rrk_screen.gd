class_name RrkScreen
extends TlcShellScreen

var module: RrkModule = null
var allows_pop = false
var default_cursor = RrkAssets.CURSOR_HAND
var spot_cursors: Dictionary = {}

func shown_cursor() -> String:
	var spot_name = hotspots.hover_name()
	if spot_name == "" or not hotspots.is_enabled(spot_name):
		return RrkAssets.CURSOR_ARROW
	return spot_cursors.get(spot_name, default_cursor)

func session() -> RrkSession:
	return module.session

func words() -> RrkWords:
	return module.words()

func open_pop() -> void:
	if allows_pop and RrkPopRules.can_open(module.session, "campsite"):
		module.show_screen("pop")

func on_key_event(event: InputEventKey) -> bool:
	if event.ctrl_pressed and event.keycode == KEY_P and allows_pop:
		open_pop()
		return true
	return false
