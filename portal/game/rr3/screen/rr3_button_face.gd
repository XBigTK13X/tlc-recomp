class_name Rr3ButtonFace
extends Node2D

var label: TlcTextLabel = null

static func create(font: TlcBitmapFont, box: Rect2i, text: String) -> Rr3ButtonFace:
	var face = Rr3ButtonFace.new()
	face.use_parent_material = true
	face.add_child(TlcInkRect.create(box, Rr3Assets.SIGN_IN_BUTTON_FILL_INK, true))
	for edge in rounded_edges(box):
		face.add_child(TlcInkRect.create(edge, Rr3Assets.SIGN_IN_BUTTON_INK, true))
	face.label = TlcTextLabel.create(font, text, Rr3Assets.SIGN_IN_BUTTON_INK, box.get_center(), TlcTextLabel.Alignment.CENTER)
	face.add_child(face.label)
	return face

static func rounded_edges(box: Rect2i) -> Array:
	var width = box.size.x - 4
	var height = box.size.y - 4
	return [
		Rect2i(box.position.x + 2, box.position.y, width, 1),
		Rect2i(box.position.x + 2, box.end.y - 1, width, 1),
		Rect2i(box.position.x, box.position.y + 2, 1, height),
		Rect2i(box.end.x - 1, box.position.y + 2, 1, height),
		Rect2i(box.position + Vector2i(1, 1), Vector2i.ONE),
		Rect2i(box.end.x - 2, box.position.y + 1, 1, 1),
		Rect2i(box.position.x + 1, box.end.y - 2, 1, 1),
		Rect2i(box.end - Vector2i(2, 2), Vector2i.ONE),
	]
