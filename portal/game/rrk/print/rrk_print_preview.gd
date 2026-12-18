class_name RrkPrintPreview
extends Sprite2D

const SAVE_SPOT = "print_save"
const CANCEL_SPOT = "print_cancel"
const BLOCK_SPOT = "print_block"
const TEXT_INK = 1
const TOP_LAYER = 4000

static func create(preview_page: Image, face: RrkTextFace, save_label: String, cancel_label: String) -> RrkPrintPreview:
	var preview = RrkPrintPreview.new()
	preview.centered = false
	preview.use_parent_material = false
	preview.z_index = TOP_LAYER
	preview.texture = ImageTexture.create_from_image(_screen_image(preview_page, face, save_label, cancel_label))
	return preview

func show_message(face: RrkTextFace, message: String) -> void:
	var screen = Image.create(RrkAssets.NATIVE_SIZE.x, RrkAssets.NATIVE_SIZE.y, false, Image.FORMAT_RGB8)
	screen.fill(RrkAssets.PRINT_PREVIEW_BACKDROP)
	_draw_button(screen, face, Rect2i(Vector2i(RrkAssets.NATIVE_SIZE.x / 2 - 100, RrkAssets.NATIVE_SIZE.y / 2 - 20), Vector2i(200, 40)), message)
	texture = ImageTexture.create_from_image(screen)

static func _screen_image(preview_page: Image, face: RrkTextFace, save_label: String, cancel_label: String) -> Image:
	var screen = Image.create(RrkAssets.NATIVE_SIZE.x, RrkAssets.NATIVE_SIZE.y, false, Image.FORMAT_RGB8)
	screen.fill(RrkAssets.PRINT_PREVIEW_BACKDROP)
	var area = RrkAssets.PRINT_PREVIEW_PAGE_RECT
	var scale = minf(float(area.size.x) / preview_page.get_width(), float(area.size.y) / preview_page.get_height())
	var reduced = preview_page.duplicate()
	reduced.resize(int(preview_page.get_width() * scale), int(preview_page.get_height() * scale), Image.INTERPOLATE_BILINEAR)
	screen.blit_rect(reduced, Rect2i(Vector2i.ZERO, reduced.get_size()), area.position + (area.size - reduced.get_size()) / 2)
	_draw_button(screen, face, RrkAssets.PRINT_PREVIEW_SAVE_RECT, save_label)
	_draw_button(screen, face, RrkAssets.PRINT_PREVIEW_CANCEL_RECT, cancel_label)
	return screen

static func _draw_button(screen: Image, face: RrkTextFace, box: Rect2i, label: String) -> void:
	screen.fill_rect(box, RrkAssets.PRINT_PREVIEW_BORDER)
	screen.fill_rect(box.grow(-2), RrkAssets.PRINT_PREVIEW_BUTTON)
	var rendered = face.rendered_text(label, TEXT_INK, false)
	var baseline = box.position.y + (box.size.y + face.ascent() - face.descent()) / 2
	var point = Vector2i(box.get_center().x - rendered.measured_width / 2, baseline) - rendered.anchor
	var pixels = rendered.image.get_data()
	var width = rendered.image.get_width()
	for row in rendered.size().y:
		for column in rendered.size().x:
			if pixels[(row * width + column) * 2 + 1] != 0:
				screen.set_pixelv(point + Vector2i(column, row), RrkAssets.PRINT_PREVIEW_BORDER)
