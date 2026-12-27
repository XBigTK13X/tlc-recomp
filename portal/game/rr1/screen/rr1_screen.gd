class_name Rr1Screen
extends TlcShellScreen

var module: Rr1Module = null
var dealt_group = Rr1Words.NO_GROUP
var chosen_group = Rr1Words.NO_GROUP

func advance_word_group() -> int:
	chosen_group = (chosen_group + 1) % module.words().group_count()
	return chosen_group

func word_group_changed() -> bool:
	return chosen_group != dealt_group

func play_help() -> void:
	pass

func control_panel_context() -> String:
	return ""
