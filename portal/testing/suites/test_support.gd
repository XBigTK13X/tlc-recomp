extends RefCounted

const FIXTURE_REGISTRY_PREFIX = "--fixture-registry="
const FIXTURE_GAME_ID = "fixture"
const MISSING_REGISTRY_PATH = "user://missing/registry.json"
const SCENE_WAIT_FRAMES = 120
const GAME_HOST_SCRIPT = "res://script/scene/host/game_host.gd"
const GAME_PICKER_SCRIPT = "res://script/scene/launcher/game_picker.gd"
const NO_GAMES_SCRIPT = "res://script/scene/launcher/no_games_installed.gd"
const SETTINGS_MENU_SCRIPT = "res://script/scene/launcher/settings_menu.gd"

static func fixture_registry_path() -> String:
	return argument_value(FIXTURE_REGISTRY_PREFIX)

static func argument_value(prefix: String) -> String:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with(prefix):
			return argument.trim_prefix(prefix)
	return ""

static func argument_list(prefix: String) -> PackedStringArray:
	return argument_value(prefix).split(",", false)

static func use_fixture_registry() -> bool:
	var path = fixture_registry_path()
	if path == "":
		return false
	Portal.Registry.load_registry(path)
	return true

static func current_scene_script() -> String:
	var current_scene = Portal.Scenes.container()
	if current_scene == null or current_scene.get_script() == null:
		return ""
	return current_scene.get_script().resource_path

static func wait_for_scene(runner: Node, script_path: String) -> Node:
	for frame_index in SCENE_WAIT_FRAMES:
		await runner.get_tree().process_frame
		var current_scene = Portal.Scenes.container()
		if current_scene != null and not current_scene.is_queued_for_deletion() and current_scene_script() == script_path:
			return current_scene
	return null

static func wait_frames(runner: Node, count: int) -> void:
	for frame_index in count:
		await runner.get_tree().process_frame

static func enter_game(runner: Node, arguments: Dictionary) -> Node:
	Portal.Scenes.goto(Portal.Scenes.GAME_HOST, arguments)
	var host = await wait_for_scene(runner, GAME_HOST_SCRIPT)
	if host == null or host.module == null:
		return null
	return host

static func clear_scene() -> void:
	var current_scene = Portal.Scenes.container()
	if current_scene != null:
		current_scene.get_parent().remove_child(current_scene)
		current_scene.free()

static func key_event(keycode: Key, pressed: bool) -> InputEventKey:
	var event = InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = keycode
	event.pressed = pressed
	return event

static func press_key(runner: Node, keycode: Key) -> void:
	runner.get_viewport().push_input(key_event(keycode, true))
	runner.get_viewport().push_input(key_event(keycode, false))

static func click_window(runner: Node, window_position: Vector2) -> void:
	for pressed in [true, false]:
		var event = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = window_position
		event.global_position = window_position
		runner.get_viewport().push_input(event)
