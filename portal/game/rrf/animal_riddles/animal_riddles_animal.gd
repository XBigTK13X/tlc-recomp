class_name RrfAnimalRiddlesAnimal
extends RefCounted

const LOG_LINE = -1
const ENTRY_LINE = 2
const HIDDEN_LINE = 3

var animal = 0
var fits = false
var line = HIDDEN_LINE
var position = Vector2i.ZERO
var width = 0
var throw_step = -1
var claw_step = -1
var column = -1

func center() -> int:
	return position.x + width / 2

func is_riding() -> bool:
	return line > LOG_LINE and line < HIDDEN_LINE and throw_step < 0 and claw_step < 0

func is_shown() -> bool:
	return line != HIDDEN_LINE

func touches(left: int, right: int) -> bool:
	return position.x <= right and position.x + width >= left

func hide() -> void:
	line = HIDDEN_LINE
	throw_step = -1
	claw_step = -1
