class_name TlcTextLabel
extends Sprite2D

enum Alignment { LEFT, CENTER }

var font: TlcBitmapFont = null
var text = ""
var ink = 0
var underline = false
var alignment = Alignment.LEFT
var anchor_point = Vector2i.ZERO
var rendered: TlcRenderedText = null

static func create(label_font: TlcBitmapFont, label_text: String, label_ink: int, point: Vector2i, label_alignment: Alignment = Alignment.LEFT, label_underline: bool = false) -> TlcTextLabel:
	var label = TlcTextLabel.new()
	label.font = label_font
	label.text = label_text
	label.ink = label_ink
	label.anchor_point = point
	label.alignment = label_alignment
	label.underline = label_underline
	label.refresh()
	return label

func _init() -> void:
	centered = false
	use_parent_material = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func set_text(value: String) -> void:
	text = value
	refresh()

func set_ink(value: int) -> void:
	ink = value
	refresh()

func set_underline(value: bool) -> void:
	underline = value
	refresh()

func set_alignment(value: Alignment) -> void:
	alignment = value
	refresh()

func place(point: Vector2i) -> void:
	anchor_point = point
	refresh()

func measure(value: String) -> int:
	return font.measure(value) if font != null else 0

func draw_origin() -> Vector2i:
	if alignment == Alignment.CENTER:
		return Vector2i(anchor_point.x - measure(text) / 2, anchor_point.y + (font.ascent() - font.descent()) / 2)
	return anchor_point

func refresh() -> void:
	if font == null:
		texture = null
		rendered = null
		return
	rendered = font.rendered_text(text, ink, underline)
	texture = rendered.texture
	position = Vector2(draw_origin() - rendered.anchor)
