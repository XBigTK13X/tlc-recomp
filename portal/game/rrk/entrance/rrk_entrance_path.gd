class_name RrkEntrancePath
extends RefCounted

var screen = null

func background() -> String:
	return ""

func music() -> String:
	return ""

func lenny_sheet() -> String:
	return ""

func lenny_start() -> String:
	return RrkEntranceTalker.START

func lenny_limit() -> int:
	return screen.session().trivia_limit()

func learn_region() -> Rect2i:
	return Rect2i()

func idle_repeats() -> bool:
	return false

func clock_sheet() -> String:
	return ""

func clock_line() -> String:
	return ""

func clock_layer() -> int:
	return 0

func clock_sequence() -> String:
	return "Shine"

func lenny_rest() -> String:
	return "Rest"

func props_restart() -> bool:
	return true

func story_follows_walk() -> bool:
	return true

func default_layer() -> int:
	return 0

func lenny_layer() -> int:
	return default_layer()

func idle_draws() -> int:
	return RrkEntranceRules.IDLE_DRAWS

func spot_layers() -> Dictionary:
	return {}

func prop_table() -> Array:
	return []

func campsite_region() -> Rect2i:
	return Rect2i()

func site_region() -> Rect2i:
	return Rect2i()

func visited_index() -> int:
	return -1

func idle_ticks() -> int:
	return 130

func build() -> void:
	pass

func arrive_from_gateway() -> void:
	pass

func prepare_site_arrival() -> void:
	pass

func arrive_from_site() -> void:
	pass

func arrive_from_learn() -> void:
	pass

func stop_cast() -> void:
	pass

func leave(_exit: RrkEntranceRules.Exit) -> void:
	pass

func leave_for_learn() -> void:
	pass

func interrupt_for_lenny() -> void:
	pass

func click(_spot_name: String) -> void:
	pass

func idle(_value: int) -> void:
	pass

func on_sound_finished(_finished_handle: int) -> void:
	pass

func remember() -> void:
	pass

func release() -> void:
	screen = null
