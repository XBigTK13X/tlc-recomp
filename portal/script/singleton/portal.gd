extends Node

var Log
var Settings
var Scenes
var Registry

var _is_shutting_down = false

func _ready() -> void:
	get_tree().set_auto_accept_quit(false)
	get_tree().set_quit_on_go_back(false)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		request_quit("window_close")
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		handle_back()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_F11 or event.physical_keycode == KEY_F11):
		toggle_fullscreen()
		get_viewport().set_input_as_handled()

func toggle_fullscreen() -> void:
	if Settings == null:
		return
	Settings.set_fullscreen(not Settings.fullscreen())

func handle_back() -> void:
	if Scenes == null:
		return
	var current_scene = Scenes.container()
	if current_scene != null and current_scene.has_method("on_back_requested"):
		current_scene.on_back_requested()
	else:
		request_quit("back_button")

func reset() -> void:
	_is_shutting_down = false
	for child in get_children():
		remove_child(child)
		child.queue_free()
	Log = _singleton("log")
	Settings = _singleton("settings")
	Registry = _singleton("game_registry")
	Scenes = _singleton("scenes")

func command_line_arguments() -> PackedStringArray:
	var arguments = OS.get_cmdline_args()
	arguments.append_array(OS.get_cmdline_user_args())
	return arguments

func is_shutting_down() -> bool:
	return _is_shutting_down

func request_quit(reason: String, exit_code: int = 0) -> void:
	if _is_shutting_down:
		return
	_is_shutting_down = true
	if Log != null:
		Log.info("Quit requested (" + reason + ")")
	if DisplayServer.get_name() != "headless":
		DisplayServer.screen_set_keep_on(false)
	get_tree().quit(exit_code)

func _singleton(file_name: String) -> Node:
	var script_path = "res://script/singleton/" + file_name + ".gd"
	var node = load(script_path).new()
	node.name = file_name
	add_child(node)
	return node
