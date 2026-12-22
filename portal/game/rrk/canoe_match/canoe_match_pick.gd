class_name RrkCanoeMatchPick
extends RefCounted

enum Outcome { IGNORED, FIRST, MATCH, LAST_MATCH, MISMATCH, SWAPPED_HINT }

var outcome = Outcome.IGNORED
var cells: Array[int] = []

func _init(pick_outcome: Outcome = Outcome.IGNORED, picked_cells: Array[int] = []) -> void:
	outcome = pick_outcome
	cells = picked_cells
