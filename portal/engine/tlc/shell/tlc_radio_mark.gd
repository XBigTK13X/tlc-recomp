class_name TlcRadioMark
extends TlcInkRect

static func create_mark(mark_rect: Rect2i, ring_ink: int, is_filled: bool) -> TlcRadioMark:
	var mark = TlcRadioMark.new()
	mark.rect = mark_rect
	mark.ink = ring_ink
	mark.filled = is_filled
	mark.refresh()
	return mark

func covers(image_x: int, image_y: int) -> bool:
	var radius = rect.size.x / 2.0
	var distance = Vector2(image_x + 0.5 - radius, image_y + 0.5 - radius).length()
	return distance <= radius and (filled or distance > radius - 1.5)
