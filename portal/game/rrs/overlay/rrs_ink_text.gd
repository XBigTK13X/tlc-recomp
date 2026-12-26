class_name RrsInkText
extends RefCounted

enum Alignment { LEFT, CENTER, RIGHT }

const SHEET_KEY = "rrs_ink_text"

var actor: TlcActor = null
var text = ""
var anchor = Vector2i.ZERO
var offset = Vector2i.ZERO
var alignment = Alignment.LEFT
var _font: TlcBitmapFont = null
var _ink = 0
var _origin = Vector2i.ZERO

static func create(screen: RrsScreen, font_key: String, value: String, ink: int, point: Vector2i, text_alignment: Alignment, layer: int) -> RrsInkText:
	var created = RrsInkText.new()
	created._font = screen.stage.pack.font(font_key)
	created._ink = ink
	created.anchor = point
	created.alignment = text_alignment
	created.actor = screen.add_actor(TlcActor.new(), layer)
	created.set_text(value)
	return created

func set_text(value: String) -> void:
	text = value
	var rendered = _font.rendered_text(value, _ink, false)
	var width = _font.measure(value)
	var left = anchor.x
	if alignment == Alignment.CENTER:
		left -= width / 2
	elif alignment == Alignment.RIGHT:
		left -= width
	_origin = Vector2i(left, anchor.y) - rendered.anchor
	var events: Array[TlcAnimationEvent] = [TlcAnimationEvent.create(0, 0, 0, 0)]
	var regions: Array[Rect2i] = [Rect2i(Vector2i.ZERO, rendered.size())]
	actor.load_sheet(TlcAnimationSheet.create(SHEET_KEY, [events], regions, rendered.texture))
	actor.set_base_position(_origin + offset)
	actor.show_event(0)

func set_offset(value: Vector2i) -> void:
	offset = value
	actor.move_to(_origin + offset)
