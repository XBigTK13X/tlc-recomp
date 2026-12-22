class_name RrkDinerLineupDrop
extends RefCounted

enum Target { SHELF, COUNTER, RETURN }

var target = Target.RETURN
var slot = -1

func _init(drop_target: Target = Target.RETURN, drop_slot: int = -1) -> void:
	target = drop_target
	slot = drop_slot
