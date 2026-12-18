class_name RrkScreen
extends TlcShellScreen

var module: RrkModule = null
var allows_pop = false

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
