class_name RrfBoardMeasureBoard
extends RefCounted

var length = 0
var blocks = 0
var is_asked = false
var is_gone = false

static func create(board_length: int, asked: bool) -> RrfBoardMeasureBoard:
	var board = RrfBoardMeasureBoard.new()
	board.length = board_length
	board.is_asked = asked
	return board
