class_name Rr2WordMineTile
extends RefCounted

var text: String = ""
var correct: bool = false
var present: bool = true
var source_group: int = -1
var source_record: int = -1

static func create(tile_text: String, is_correct: bool, group_index: int = -1, record_index: int = -1) -> Rr2WordMineTile:
	var tile = Rr2WordMineTile.new()
	tile.text = tile_text
	tile.correct = is_correct
	tile.source_group = group_index
	tile.source_record = record_index
	return tile
