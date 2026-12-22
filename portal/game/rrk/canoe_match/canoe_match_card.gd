class_name RrkCanoeMatchCard
extends RefCounted

var first = 0
var second = 0

func _init(first_item: int = 0, second_item: int = 0) -> void:
	first = first_item
	second = second_item

func matches(other: RrkCanoeMatchCard) -> bool:
	return first == other.first and second == other.second

func mirrors(other: RrkCanoeMatchCard) -> bool:
	return first == other.second and second == other.first
