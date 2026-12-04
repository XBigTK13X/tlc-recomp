extends Node

const BOOTSTRAP = "Bootstrap"
const GAME_PICKER = "launcher/game_picker"
const GAME_HOST = "host/game_host"
const SETTINGS_MENU = "launcher/settings_menu"
const NO_GAMES_INSTALLED = "launcher/no_games_installed"
const PACK_SPIKE = "dev/pack_spike"
const PACK_BROWSER = "dev/pack_browser"

const FIRST_SCENE = GAME_PICKER

const SCENE_ARGUMENT_PREFIX = "--scene="
const GAME_ARGUMENT_PREFIX = "--game="

func startup_route(arguments: PackedStringArray) -> Dictionary:
	var route = {"scene": FIRST_SCENE, "arguments": {}}
	for argument in arguments:
		if argument.begins_with(SCENE_ARGUMENT_PREFIX):
			route.scene = argument.trim_prefix(SCENE_ARGUMENT_PREFIX)
	for argument in arguments:
		if argument.begins_with(GAME_ARGUMENT_PREFIX):
			route.scene = GAME_HOST
			route.arguments = {"game_id": argument.trim_prefix(GAME_ARGUMENT_PREFIX)}
	return route

func goto(scene_name: String, arguments: Dictionary = {}) -> void:
	if scene_name == BOOTSTRAP:
		call_deferred("bootstrap_again")
		return
	call_deferred("_load_scene", "res://script/scene/" + scene_name + ".gd", arguments)

func container() -> Node:
	return get_node_or_null("/root/Container")

func quit() -> void:
	Portal.request_quit("menu_quit")

func bootstrap_again() -> void:
	_free_current_container()
	get_tree().change_scene_to_file("res://scene/Bootstrap/Bootstrap.tscn")

func _free_current_container() -> void:
	var last_scene = container()
	if last_scene != null:
		get_node("/root").remove_child(last_scene)
		last_scene.queue_free()

func _load_scene(scene_path: String, arguments: Dictionary) -> void:
	if not ResourceLoader.exists(scene_path):
		Portal.Log.error("Scene script missing: " + scene_path + ", falling back to " + FIRST_SCENE)
		scene_path = "res://script/scene/" + FIRST_SCENE + ".gd"
		arguments = {}
	Portal.Log.info("Loading scene: " + scene_path)
	_free_current_container()
	var scene_script = load(scene_path)
	var next_container = scene_script.init_container()
	next_container.name = "Container"
	if next_container is Control:
		next_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	next_container.set_script(scene_script)
	if next_container.has_method("configure"):
		next_container.configure(arguments)
	get_node("/root").add_child(next_container)
