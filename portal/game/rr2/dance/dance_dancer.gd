class_name Rr2Dancer
extends RefCounted

enum Place { BALE, HELD, FLOOR }

var name: String = ""
var sound_key_index: int = 0
var kind: int = 0
var rank: int = 0
var column: int = 0
var place: Place = Place.BALE
