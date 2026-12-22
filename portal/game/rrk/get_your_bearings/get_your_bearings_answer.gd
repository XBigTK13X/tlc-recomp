class_name RrkGetYourBearingsAnswer
extends RefCounted

enum Outcome { IGNORED, FOUND, LANDMARK, NEXT_CLUE, NARROW }

var outcome: Outcome = Outcome.IGNORED
var landmark = 0
var sound_suffix = ""
var cells: Array[Vector2i] = []

func _init(answer_outcome: Outcome = Outcome.IGNORED, answer_cells: Array[Vector2i] = []) -> void:
	outcome = answer_outcome
	cells = answer_cells
