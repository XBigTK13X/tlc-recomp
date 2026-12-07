class_name TlcKeyLetters
extends RefCounted

const LABEL_Z_INDEX = 1
const FIRST_CEL = 0

var font: TlcBitmapFont = null
var ink = 0
var baseline_rise = 0
var pressed_cel = 0
var pressed_offset = 0
var keys: Array[TlcActor] = []
var labels: Array[TlcTextLabel] = []

func add_key(key: TlcActor, letter: String) -> TlcTextLabel:
	var label = TlcTextLabel.create(font, letter, ink, key.base_position)
	label.z_index = LABEL_Z_INDEX
	key.add_child(label)
	_place(key, label, FIRST_CEL)
	keys.append(key)
	labels.append(label)
	return label

func update() -> void:
	for ii in keys.size():
		var cel = keys[ii].drawn_cels[0].cel if not keys[ii].drawn_cels.is_empty() else FIRST_CEL
		_place(keys[ii], labels[ii], cel)

func _place(key: TlcActor, label: TlcTextLabel, cel: int) -> void:
	var cel_size = key.sheet.cel_size(cel)
	var offset = pressed_offset if cel == pressed_cel else 0
	var point = key.base_position + Vector2i((cel_size.x - label.measure(label.text)) / 2 + offset, cel_size.y + offset - baseline_rise)
	if point != label.anchor_point:
		label.place(point)
