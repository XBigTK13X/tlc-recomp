class_name RrkTextLabel
extends TlcTextLabel

var face: RrkTextFace = null

static func make(label_face: RrkTextFace, label_text: String, label_ink: int, point: Vector2i, label_alignment: Alignment = Alignment.LEFT, label_underline: bool = false) -> RrkTextLabel:
	var label = RrkTextLabel.new()
	label.face = label_face
	label.text = label_text
	label.ink = label_ink
	label.anchor_point = point
	label.alignment = label_alignment
	label.underline = label_underline
	label.refresh()
	return label

func measure(value: String) -> int:
	return face.measure(value) if face != null else 0

func draw_origin() -> Vector2i:
	if alignment == Alignment.CENTER:
		return Vector2i(anchor_point.x - measure(text) / 2, anchor_point.y + (face.ascent() - face.descent()) / 2)
	return anchor_point

func refresh() -> void:
	if face == null:
		texture = null
		rendered = null
		return
	rendered = face.rendered_text(text, ink, underline)
	texture = rendered.texture
	position = Vector2(draw_origin() - rendered.anchor)
