class_name TlcRadioGroup
extends RefCounted

var name = ""
var options: Array = []
var selected = 0
var label = ""
var horizontal = false
var dots: Array[TlcRadioMark] = []

func select(option_index: int) -> void:
	selected = clampi(option_index, 0, options.size() - 1)
	for ii in dots.size():
		dots[ii].visible = ii == selected

func spot_name(option_index: int) -> String:
	return "radio:%s:%d" % [name, option_index]
