class_name RrfMissingWordsPage
extends RefCounted

const UNDERSCORE = "_"
const PAGE_CEL = 0

var actor: TlcActor = null
var image: Image = null
var origin = Vector2i.ZERO
var highlighted = RrfMissingWordsRules.NOTHING
var blank_rects: Array[Rect2i] = []
var phrase_ends: Array[Vector2i] = []
var _screen: RrfScreen = null
var _rules: RrfMissingWordsRules = null
var _font: TlcBitmapFont = null
var _paper: Image = null
var _pictures: TlcAnimationSheet = null

static func create(screen: RrfScreen, rules: RrfMissingWordsRules, font: TlcBitmapFont) -> RrfMissingWordsPage:
	var page = RrfMissingWordsPage.new()
	page._screen = screen
	page._rules = rules
	page._font = font
	var sheet = screen.stage.pack.sheet(RrfAssets.MISSING_WORDS_PAGE_SHEET)
	var event = sheet.frame_front_cel(0, PAGE_CEL)
	page.origin = Vector2i(event.offset_x, event.offset_y)
	page._paper = sheet.atlas_texture.get_image().get_region(sheet.cel_regions[event.code])
	page._pictures = screen.stage.pack.sheet(RrfAssets.MISSING_WORDS_PICTURE_SHEET)
	page.image = page.render(RrfMissingWordsRules.NOTHING)
	page.actor = RrfMissingWordsBoard.image_actor(screen, RrfMissingWordsBoard.image_sheet(page.image), RrfAssets.MISSING_WORDS_PAGE_LAYER, page.origin)
	return page

func rect() -> Rect2i:
	return Rect2i(origin, _paper.get_size())

func show(highlight: int) -> void:
	highlighted = highlight
	set_image(render(highlight))

func set_image(shown: Image) -> void:
	image = shown
	(actor.sheet.atlas_texture as ImageTexture).update(image)

func render(highlight: int) -> Image:
	var block = _layout(highlight)
	var composed: Image = _paper.duplicate()
	_overlay(composed, block.image, RrfAssets.MISSING_WORDS_TEXT_RECT.position - origin - block.anchor)
	var event = _pictures.frame_front_cel(0, _rules.picture_frame())
	var picture = _pictures.atlas_texture.get_image().get_region(_pictures.cel_regions[event.code])
	_overlay(composed, picture, Vector2i(event.offset_x, event.offset_y) - origin)
	block.free()
	return composed

func image_with_words(board: RrfMissingWordsBoard) -> Image:
	var composed: Image = image.duplicate()
	for blank in RrfMissingWordsRules.BLANK_COUNT:
		var word = _rules.placed(blank)
		if word != RrfMissingWordsRules.NOTHING:
			_overlay(composed, board.pictures[word], board.blank_word_position(blank, word) - origin)
	return composed

func blank_at(point: Vector2i) -> int:
	for blank in blank_rects.size():
		if blank_rects[blank].has_point(point):
			return blank
	return RrfMissingWordsRules.NOTHING

func blank_near(point: Vector2i, margin: int) -> int:
	var nearest = RrfMissingWordsRules.NOTHING
	var nearest_distance = INF
	for blank in blank_rects.size():
		var distance = Vector2(point - blank_rects[blank].get_center()).length()
		if blank_rects[blank].grow(margin).has_point(point) and distance < nearest_distance:
			nearest = blank
			nearest_distance = distance
	return nearest

func phrase_at(point: Vector2i) -> int:
	for phrase in phrase_ends.size():
		var end = phrase_ends[phrase]
		var top = end.y - _font.ascent()
		if point.y < top or (point.y < top + _font.line_height() and point.x < end.x):
			return phrase
	return RrfMissingWordsRules.NOTHING

func _overlay(target: Image, picture: Image, point: Vector2i) -> void:
	target.blit_rect_mask(picture, picture, Rect2i(Vector2i.ZERO, picture.get_size()), point)

func _layout(highlight: int) -> TlcTextBlock:
	var runs: Array[TlcTextBlock.Run] = []
	var blank_marks: Dictionary = {}
	var ends: Array[int] = []
	var length = 0
	var phrases = _rules.phrases()
	for phrase in phrases.size():
		var entry: Dictionary = phrases[phrase]
		var ink = RrfAssets.MISSING_WORDS_HIGHLIGHT_INK if phrase == highlight else RrfAssets.MISSING_WORDS_TEXT_INK
		var blank = int(entry[RrfMissingWordsRules.FIELD_BLANK])
		if phrase > 0:
			length += _add_run(runs, " ", RrfAssets.MISSING_WORDS_TEXT_INK)
		length += _add_run(runs, str(entry.before), ink)
		if blank != RrfMissingWordsRules.NOTHING:
			length += _add_run(runs, UNDERSCORE.repeat(RrfAssets.MISSING_WORDS_BLANK_LENGTH), ink, true)
			blank_marks[blank] = length
			length += _add_run(runs, str(entry.after), ink)
		ends.append(length)
	var block = TlcTextBlock.create(_font, runs, RrfAssets.MISSING_WORDS_TEXT_RECT.size.x, RrfAssets.MISSING_WORDS_TEXT_RECT.position, 0, -1, 1, true)
	var blank_width = int(_font.glyph_for(UNDERSCORE.unicode_at(0)).advance) * RrfAssets.MISSING_WORDS_BLANK_LENGTH
	blank_rects.resize(RrfMissingWordsRules.BLANK_COUNT)
	blank_rects.fill(Rect2i())
	for blank in blank_marks:
		var pen = block.pen_at(blank_marks[blank])
		blank_rects[blank] = Rect2i(pen.x - blank_width, pen.y - _font.ascent(), blank_width, _font.line_height())
	phrase_ends.clear()
	for end in ends:
		phrase_ends.append(block.pen_at(end))
	return block

func _add_run(runs: Array[TlcTextBlock.Run], text: String, ink: int, underline: bool = false) -> int:
	runs.append(TlcTextBlock.text_run(text, ink, underline))
	return TlcBitmapFont.character_codes(text).size()
