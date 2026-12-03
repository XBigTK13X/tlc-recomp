extends Control

func _ready():
	randomize()
	Scenes.goto(Scenes.FIRST_SCENE)
