extends Node

const ASEQ_VIEWER = "res://scene/dev/aseq_viewer.tscn"
const TITLE_SCREEN = "res://scene/game/title_screen.tscn"
const SIGN_IN_SCREEN = "res://scene/game/sign_in_screen.tscn"
const STATION_HUB = "res://scene/game/station_hub.tscn"
const SORTER_GAME = "res://scene/game/sorter_game.tscn"
const LABEL_GAME = "res://scene/game/label_game.tscn"
const MATCH_GAME = "res://scene/game/match_game.tscn"
const TRAIN_GAME = "res://scene/game/train_game.tscn"

var FIRST_SCENE: String = TITLE_SCREEN

func goto(scene_path: String):
	SpeechQueue.clear()
	call_deferred("_change_scene", scene_path)

func _change_scene(scene_path: String):
	if get_tree() != null:
		get_tree().change_scene_to_file(scene_path)

func quit():
	if get_tree() != null:
		get_tree().quit(0)
