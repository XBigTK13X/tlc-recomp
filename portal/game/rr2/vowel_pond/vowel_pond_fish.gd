class_name Rr2VowelPondFish
extends RefCounted

var group: int = 0
var record_index: int = 0
var word: String = ""
var sound_id: int = -1
var side: int = 0
var present: bool = true
var from_left: bool = false

static func create(fish_group: int, fish_record_index: int, record: Dictionary, fish_side: int) -> Rr2VowelPondFish:
	var fish = Rr2VowelPondFish.new()
	fish.group = fish_group
	fish.record_index = fish_record_index
	fish.word = record.word
	fish.sound_id = record.sound_id
	fish.side = fish_side
	return fish
