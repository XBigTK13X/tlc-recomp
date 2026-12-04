extends RefCounted

const ROUND_TRIP_SETTINGS_PATH = "user://portal/settings_round_trip.cfg"

func run(runner: Node) -> void:
	_test_services_exposed(runner)
	_test_settings_defaults(runner)
	_test_settings_round_trip(runner)
	_test_startup_routes(runner)
	await _test_game_argument_reaches_game_host(runner)

func _test_services_exposed(runner: Node) -> void:
	runner.assert_true(Portal.Log != null, "Portal.Log is exposed")
	runner.assert_true(Portal.Settings != null, "Portal.Settings is exposed")
	runner.assert_true(Portal.Scenes != null, "Portal.Scenes is exposed")
	runner.assert_true(Portal.Registry != null, "Portal.Registry is exposed")

func _test_settings_defaults(runner: Node) -> void:
	DirAccess.remove_absolute(ROUND_TRIP_SETTINGS_PATH)
	Portal.Settings.load_from_disk(ROUND_TRIP_SETTINGS_PATH)
	runner.assert_true(FileAccess.file_exists(ROUND_TRIP_SETTINGS_PATH), "settings file is created on first load")
	runner.assert_true(Portal.Settings.fullscreen() == false, "fullscreen defaults to false")
	runner.assert_true(Portal.Settings.scaling_mode() == "fit", "scaling_mode defaults to fit")
	runner.assert_true(Portal.Settings.master_volume_percent() == 100, "master_volume_percent defaults to 100")
	runner.assert_true(Portal.Settings.last_game_id() == "", "last_game_id defaults to empty")

func _test_settings_round_trip(runner: Node) -> void:
	Portal.Settings.set_fullscreen(true)
	Portal.Settings.set_scaling_mode("integer")
	Portal.Settings.set_master_volume_percent(35)
	Portal.Settings.set_last_game_id("rr1")
	Portal.Settings.set_scaling_mode("stretched")
	var reloaded = load("res://script/singleton/settings.gd").new()
	reloaded.load_from_disk(ROUND_TRIP_SETTINGS_PATH)
	runner.assert_true(reloaded.fullscreen() == true, "fullscreen round-trips")
	runner.assert_true(reloaded.scaling_mode() == "integer", "scaling_mode round-trips and rejects unknown modes")
	runner.assert_true(reloaded.master_volume_percent() == 35, "master_volume_percent round-trips")
	runner.assert_true(reloaded.last_game_id() == "rr1", "last_game_id round-trips")
	reloaded.free()
	var config = ConfigFile.new()
	config.load(ROUND_TRIP_SETTINGS_PATH)
	runner.assert_true(config.get_value("audio", "master_volume_percent") == 35, "settings are persisted on disk")
	Portal.Settings.set_fullscreen(false)
	Portal.Settings.load_from_disk()

func _test_startup_routes(runner: Node) -> void:
	var default_route = Portal.Scenes.startup_route(PackedStringArray([]))
	runner.assert_true(default_route.scene == Portal.Scenes.FIRST_SCENE, "no arguments routes to FIRST_SCENE")
	var scene_route = Portal.Scenes.startup_route(PackedStringArray(["--scene=dev/pack_spike"]))
	runner.assert_true(scene_route.scene == Portal.Scenes.PACK_SPIKE, "--scene overrides FIRST_SCENE")
	var game_route = Portal.Scenes.startup_route(PackedStringArray(["--scene=dev/pack_spike", "--game=rr1"]))
	runner.assert_true(game_route.scene == Portal.Scenes.GAME_HOST, "--game routes to GameHost")
	runner.assert_true(game_route.arguments.get("game_id") == "rr1", "--game passes the game id")

func _test_game_argument_reaches_game_host(runner: Node) -> void:
	var route = Portal.Scenes.startup_route(PackedStringArray(["--game=rr1"]))
	Portal.Scenes.goto(route.scene, route.arguments)
	await runner.get_tree().process_frame
	await runner.get_tree().process_frame
	var host = Portal.Scenes.container()
	runner.assert_true(host != null and host.get_script().resource_path == "res://script/scene/host/game_host.gd", "--game=rr1 loads GameHost")
	runner.assert_true(host != null and host.game_id == "rr1", "GameHost receives rr1")
	if host != null:
		host.get_parent().remove_child(host)
		host.free()
