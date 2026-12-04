extends Control

func _ready() -> void:
	call_deferred("_init_global_state")

func _init_global_state() -> void:
	Portal.reset()
	Portal.Settings.load_from_disk()
	var route = Portal.Scenes.startup_route(Portal.command_line_arguments())
	Portal.Scenes.goto(route.scene, route.arguments)
