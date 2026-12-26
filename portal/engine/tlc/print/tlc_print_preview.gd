class_name TlcPrintPreview
extends Sprite2D

const SAVE_SPOT = "print_save"
const CANCEL_SPOT = "print_cancel"
const BLOCK_SPOT = "print_block"
const TEXT_INK = 1
const TOP_LAYER = 4000

var style: TlcPrintStyle = null
var screen_size = Vector2i.ZERO

static func create(page: Image, preview_style: TlcPrintStyle, preview_size: Vector2i) -> TlcPrintPreview:
	var preview = TlcPrintPreview.new()
	preview.style = preview_style
	preview.screen_size = preview_size
	preview.centered = false
	preview.use_parent_material = false
	preview.z_index = TOP_LAYER
	preview.show_page(page)
	return preview

func show_page(page: Image) -> void:
	var picture = _blank_picture()
	var area = style.page_rect
	var reduction = minf(float(area.size.x) / page.get_width(), float(area.size.y) / page.get_height())
	var reduced = page.duplicate()
	reduced.resize(int(page.get_width() * reduction), int(page.get_height() * reduction), Image.INTERPOLATE_BILINEAR)
	picture.blit_rect(reduced, Rect2i(Vector2i.ZERO, reduced.get_size()), area.position + (area.size - reduced.get_size()) / 2)
	_draw_button(picture, style.save_rect, style.save_label)
	_draw_button(picture, style.cancel_rect, style.cancel_label)
	texture = ImageTexture.create_from_image(picture)

func show_message(message: String) -> void:
	var picture = _blank_picture()
	_draw_button(picture, Rect2i(screen_size / 2 - style.message_size / 2, style.message_size), message)
	texture = ImageTexture.create_from_image(picture)

func _blank_picture() -> Image:
	var picture = Image.create(screen_size.x, screen_size.y, false, Image.FORMAT_RGB8)
	picture.fill(style.backdrop)
	return picture

func _draw_button(picture: Image, box: Rect2i, label: String) -> void:
	picture.fill_rect(box, style.border)
	picture.fill_rect(box.grow(-2), style.button)
	var rendered = style.font.rendered_text(label, TEXT_INK, false)
	var baseline = box.position.y + (box.size.y + style.font.ascent() - style.font.descent()) / 2
	var point = Vector2i(box.get_center().x - rendered.measured_width / 2, baseline) - rendered.anchor
	var pixels = rendered.image.get_data()
	var width = rendered.image.get_width()
	for row in rendered.size().y:
		for column in rendered.size().x:
			if pixels[(row * width + column) * 2 + 1] != 0:
				picture.set_pixelv(point + Vector2i(column, row), style.border)
