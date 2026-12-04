extends RefCounted

func run(runner: Node) -> void:
	runner.assert_true(Portal != null, "Portal autoload is present")
	runner.assert_true(ProjectSettings.get_setting("application/config/name") == "The Learning Company Portal", "project name is set")
	runner.assert_true(ResourceLoader.exists("res://script/scene/" + Portal.Scenes.FIRST_SCENE + ".gd"), "FIRST_SCENE script exists")
