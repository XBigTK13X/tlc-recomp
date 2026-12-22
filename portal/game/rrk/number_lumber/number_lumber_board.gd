class_name RrkNumberLumberBoard
extends RefCounted

enum Kind { ROCK, LOG, TURTLE, GRASS }

var level = 1
var cells = 0
var log_cells: Array[int] = []
var turtle_cells: Array[int] = []
var grass_cells: Array[int] = []
var buttons: Array[int] = []

func kind_of(cell: int) -> Kind:
	if log_cells.has(cell):
		return Kind.LOG
	if turtle_cells.has(cell):
		return Kind.TURTLE
	if grass_cells.has(cell):
		return Kind.GRASS
	return Kind.ROCK
