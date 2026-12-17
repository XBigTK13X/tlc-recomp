class_name RrkTextField
extends TlcTextField

const CARET_WIDTH = 2
const SPACE_CHARACTER = " "

var face: RrkTextFace = null

static func make(field_face: RrkTextFace, field_ink: int, point: Vector2i, length_limit: int, width_limit: int) -> RrkTextField:
	var field = RrkTextField.new()
	field.face = field_face
	field.ink = field_ink
	field.anchor_point = point
	field.max_length = length_limit
	field.max_width = width_limit
	field.caret_size = Vector2i(CARET_WIDTH, field_face.line_height())
	field.caret_offset = Vector2i(DEFAULT_CARET_GAP, -field_face.ascent())
	field.caret = TlcInkRect.create(Rect2i(Vector2i.ZERO, field.caret_size), field_ink, true)
	field.add_child(field.caret)
	field.refresh()
	return field

func measure(value: String) -> int:
	return face.measure(value) if face != null else 0

func draw_origin() -> Vector2i:
	return anchor_point

func refresh() -> void:
	if face == null:
		return
	rendered = face.rendered_text(text, ink, underline)
	texture = rendered.texture
	position = Vector2(draw_origin() - rendered.anchor)
	_place_caret()

func handle_character(character: String) -> bool:
	if character.length() != 1:
		return false
	var upper = character.to_upper()
	var code = upper.unicode_at(0)
	if upper != SPACE_CHARACTER and (code < "A".unicode_at(0) or code > "Z".unicode_at(0)):
		return false
	if text.length() >= max_length or measure(text) >= max_width:
		return false
	set_text(text + upper)
	key_accepted.emit()
	return true

func _place_caret() -> void:
	if caret == null or face == null:
		return
	var rect = caret_rect()
	rect.position -= Vector2i(position)
	caret.place(rect)
