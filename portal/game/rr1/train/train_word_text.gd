class_name TrainWordText
extends RefCounted

var label: TlcTextLabel = null
var letters: Array[TlcTextLabel] = []
var home: Node2D = null

static func attach(node: Node2D, owner_node: Node2D) -> void:
	var parent = node.get_parent()
	if parent == owner_node:
		return
	if parent != null:
		parent.remove_child(node)
	owner_node.add_child(node)

func labels() -> Array[TlcTextLabel]:
	var result: Array[TlcTextLabel] = [label]
	result.append_array(letters)
	return result

func detach() -> void:
	hide()
	for text_label in labels():
		attach(text_label, home)

func hide() -> void:
	label.visible = false
	for letter_label in letters:
		letter_label.visible = false

func show_on(actor: TlcActor, text: String, center_offset: Vector2i, letter_offset: Vector2i, flags: Array) -> void:
	if actor == null or text == "" or not actor.is_active() or actor.drawn_cels.is_empty():
		hide()
		return
	for text_label in labels():
		attach(text_label, actor)
	var center = TrainBoard.cel_center(actor)
	if flags.is_empty():
		for letter_label in letters:
			letter_label.visible = false
		label.text = text
		label.ink = Rr1Assets.TRAIN_WORD_INK
		label.place(center + center_offset)
		label.visible = true
		return
	label.visible = false
	var letter_x = center.x + letter_offset.x - label.font.measure(text) / 2
	var baseline = center.y + letter_offset.y
	for ii in letters.size():
		var letter_label = letters[ii]
		if ii >= text.length():
			letter_label.visible = false
			continue
		var flagged = ii < flags.size() and flags[ii]
		letter_label.text = text[ii]
		letter_label.ink = Rr1Assets.TRAIN_HIGHLIGHT_INK if flagged else Rr1Assets.TRAIN_WORD_INK
		letter_label.place(Vector2i(letter_x, baseline))
		letter_label.visible = true
		letter_x += label.font.measure(text[ii])
