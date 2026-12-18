class_name RrkEntrancePath
extends RefCounted

var screen = null

func background() -> String:
	return ""

func music() -> String:
	return ""

func lenny_sheet() -> String:
	return ""

func clock_sheet() -> String:
	return ""

func clock_line() -> String:
	return ""

func clock_layer() -> int:
	return 0

func default_layer() -> int:
	return 0

func prop_table() -> Array:
	return []

func west_region() -> Rect2i:
	return Rect2i()

func southeast_region() -> Rect2i:
	return Rect2i()

func visited_index() -> int:
	return -1

func idle_ticks() -> int:
	return 130

func build() -> void:
	pass

func arrive_from_gateway() -> void:
	pass

func arrive_from_site() -> void:
	pass

func arrive_from_learn() -> void:
	pass

func stop_cast() -> void:
	pass

func leave(_exit: RrkEntranceRules.Exit) -> void:
	pass

func click(_spot_name: String) -> void:
	pass

func idle(_value: int) -> void:
	pass

func on_sound_finished(_finished_handle: int) -> void:
	pass

func release() -> void:
	screen = null
