class_name RrkTextBlock
extends TlcTextBlock

var face: RrkTextFace = null
var base_ink = 0

static func make(block_face: RrkTextFace, block_runs: Array[TlcTextBlock.Run], block_width: int, point: Vector2i, adjustment: int = DEFAULT_LINE_ADJUSTMENT, baseline: int = -1) -> RrkTextBlock:
	var block = RrkTextBlock.new()
	block.face = block_face
	block.runs = block_runs
	block.wrap_width = block_width
	block.origin = point
	block.line_adjustment = adjustment
	block.baseline_offset = block_face.ascent() if baseline < 0 else baseline
	block.refresh()
	return block

static func make_words(block_face: RrkTextFace, sentence: String, ink: int, block_width: int, point: Vector2i) -> RrkTextBlock:
	var word_runs: Array[TlcTextBlock.Run] = []
	var words = sentence.split(" ", false)
	for ii in words.size():
		word_runs.append(TlcTextBlock.text_run(words[ii] + (" " if ii < words.size() - 1 else ""), ink))
	var block = make(block_face, word_runs, block_width, point)
	block.base_ink = ink
	return block

func set_highlight(word_count: int, ink: int) -> void:
	for ii in runs.size():
		runs[ii].ink = ink if ii < word_count else base_ink
	refresh()

func line_advance() -> int:
	return face.line_height() - line_adjustment

func _advance(code: int) -> int:
	return face.advance(code)

func _paint() -> void:
	var placements: Array = []
	var underline_rects: Array = []
	var bounds = Rect2i(0, 0, 1, 1)
	for line_index in _lines.size():
		var line = _lines[line_index]
		var line_top = line_index * line_advance()
		var baseline = line_top + baseline_offset
		var pen_x = line.offset
		for ii in range(line.start, line.end):
			var code = _codes[ii]
			if code == LINE_FEED or code == CARRIAGE_RETURN:
				continue
			if code == TAB:
				pen_x = _tab_stop(pen_x, 0)
				continue
			var run = runs[_run_indices[ii]]
			var advance = face.advance(code)
			var pen = Vector2i(pen_x, baseline)
			if code != SPACE and face.glyph(code).size != Vector2i.ZERO:
				placements.append([code, pen, run.ink])
				bounds = bounds.merge(face.glyph_rect(code, pen))
			if run.underline and advance > 0:
				var underline_rect = Rect2i(pen_x, baseline + face.underline_top(), advance, face.underline_thickness())
				underline_rects.append([underline_rect, run.ink])
				bounds = bounds.merge(underline_rect)
			pen_x += advance
		_end_pen = Vector2i(pen_x, baseline)
	anchor = -bounds.position
	image = face.paint(bounds, placements, underline_rects)
	texture = ImageTexture.create_from_image(image)
