class_name RrkGetYourBearingsClue
extends RefCounted

var sound = 0
var kind = 0
var letter = ""

func _init(clue_sound: int = 0, clue_kind: int = 0, clue_letter: String = "") -> void:
	sound = clue_sound
	kind = clue_kind
	letter = clue_letter
