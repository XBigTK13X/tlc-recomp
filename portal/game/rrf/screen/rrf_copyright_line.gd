class_name RrfCopyrightLine
extends Sprite2D

var line_count = 0

static func create(font: TlcBitmapFont, text: String) -> RrfCopyrightLine:
	var runs: Array[TlcTextBlock.Run] = [TlcTextBlock.text_run(text, RrfAssets.OPENING_COPYRIGHT_INK)]
	var rect = RrfAssets.OPENING_COPYRIGHT_RECT
	var block = TlcTextBlock.create(font, runs, rect.size.x, rect.position, 0)
	var line = RrfCopyrightLine.new()
	line.name = "CopyrightLine"
	line.centered = false
	line.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	line.texture = ImageTexture.create_from_image(_colored(block.image))
	line.position = Vector2(rect.position - block.anchor)
	line.line_count = block.line_count()
	block.free()
	return line

static func _colored(indices: Image) -> Image:
	var colored = Image.create_empty(indices.get_width(), indices.get_height(), false, Image.FORMAT_RGBA8)
	for row in indices.get_height():
		for column in indices.get_width():
			if indices.get_pixel(column, row).a > 0.5:
				colored.set_pixel(column, row, RrfAssets.OPENING_COPYRIGHT_COLOR)
	return colored
