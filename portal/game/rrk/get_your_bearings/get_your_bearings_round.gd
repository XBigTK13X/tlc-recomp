class_name RrkGetYourBearingsRound
extends RefCounted

var level = 1
var hiding = Vector2i.ZERO
var clues: Array[RrkGetYourBearingsClue] = []
var clue_index = 0
var misses = 0
var dead: Array[Vector2i] = []
