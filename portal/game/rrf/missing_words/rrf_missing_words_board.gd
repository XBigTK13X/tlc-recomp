class_name RrfMissingWordsBoard
extends RefCounted

var list_actors: Array[TlcActor] = []
var blank_actors: Array[TlcActor] = []
var carried_actor: TlcActor = null
var pictures: Array[Image] = []
var _screen: RrfScreen = null
var _rules: RrfMissingWordsRules = null
var _page: RrfMissingWordsPage = null
var _font: TlcBitmapFont = null
var _sheets: Array[TlcAnimationSheet] = []
var _point = Vector2i.ZERO

static func create(screen: RrfScreen, rules: RrfMissingWordsRules, page: RrfMissingWordsPage, font: TlcBitmapFont) -> RrfMissingWordsBoard:
	var board = RrfMissingWordsBoard.new()
	board._screen = screen
	board._rules = rules
	board._page = page
	board._font = font
	board.deal()
	return board

static func image_sheet(image: Image) -> TlcAnimationSheet:
	var events: Array[TlcAnimationEvent] = [
		TlcAnimationEvent.create(0, 0, 0, 0),
		TlcAnimationEvent.create(0, 0, TlcActor.AnimationCode.END, 0),
	]
	var regions: Array[Rect2i] = [Rect2i(Vector2i.ZERO, image.get_size())]
	return TlcAnimationSheet.create("image", [events], regions, ImageTexture.create_from_image(image))

static func image_actor(screen: RrfScreen, sheet: TlcAnimationSheet, layer: int, position: Vector2i) -> TlcActor:
	var actor = TlcActor.new()
	actor.load_sheet(sheet)
	actor.base_position = position
	screen.add_actor(actor, layer)
	actor.show_frame(0, 0)
	return actor

static func word_picture(font: TlcBitmapFont, word: String) -> Image:
	var runs: Array[TlcTextBlock.Run] = [TlcTextBlock.text_run(word, RrfAssets.MISSING_WORDS_TEXT_INK)]
	var block = TlcTextBlock.create(font, runs, TlcStage.NATIVE_SIZE.x, Vector2i.ZERO, 0)
	var margin = RrfAssets.WORD_PICTURE_MARGIN
	var size = Vector2i(block.line_rect(0).size.x + margin.x, font.line_height() + margin.y)
	var picture = Image.create_empty(size.x, size.y, false, block.image.get_format())
	picture.blit_rect(block.image, Rect2i(Vector2i.ZERO, block.image.get_size()), margin / 2 - block.anchor)
	block.free()
	return picture

static func list_position(word: int) -> Vector2i:
	return RrfAssets.MISSING_WORDS_LIST_ORIGIN + Vector2i(0, RrfAssets.MISSING_WORDS_LIST_PITCH * word)

func deal() -> void:
	clear()
	for choice in _rules.choices():
		var picture = word_picture(_font, str(choice[RrfMissingWordsRules.FIELD_WORD]))
		pictures.append(picture)
		_sheets.append(image_sheet(picture))
	for word in pictures.size():
		list_actors.append(image_actor(_screen, _sheets[word], RrfAssets.MISSING_WORDS_LIST_LAYER, list_position(word)))
	for blank in RrfMissingWordsRules.BLANK_COUNT:
		blank_actors.append(image_actor(_screen, _sheets[0], RrfAssets.MISSING_WORDS_BLANK_LAYER, Vector2i.ZERO))
	carried_actor = image_actor(_screen, _sheets[0], RrfAssets.MISSING_WORDS_CARRIED_LAYER, Vector2i.ZERO)
	refresh()

func refresh() -> void:
	for word in list_actors.size():
		list_actors[word].show_frame(0, 0 if _rules.is_listed(word) else -1)
	for blank in blank_actors.size():
		var word = _rules.placed(blank)
		if word == RrfMissingWordsRules.NOTHING:
			blank_actors[blank].hide_actor()
		else:
			_show_word(blank_actors[blank], word, blank_word_position(blank, word))
	var carried = _rules.carried()
	if carried == RrfMissingWordsRules.NOTHING:
		carried_actor.hide_actor()
	else:
		_show_word(carried_actor, carried, _point - pictures[carried].get_size() / 2)

func blank_word_position(blank: int, word: int) -> Vector2i:
	var rect = _page.blank_rects[blank]
	return rect.position + (rect.size - pictures[word].get_size()) / 2

func word_at(point: Vector2i) -> int:
	for word in pictures.size():
		if _rules.is_listed(word) and Rect2i(list_position(word), pictures[word].get_size()).has_point(point):
			return word
	return RrfMissingWordsRules.NOTHING

func carry_to(point: Vector2i) -> void:
	_point = point
	var carried = _rules.carried()
	if carried != RrfMissingWordsRules.NOTHING and carried_actor != null:
		carried_actor.move_to(point - pictures[carried].get_size() / 2)

func set_covered(covered: bool) -> void:
	if is_instance_valid(carried_actor) and _rules.carried() != RrfMissingWordsRules.NOTHING:
		carried_actor.visible = not covered

func hide_blanks() -> void:
	for actor in blank_actors:
		actor.hide_actor()

func clear() -> void:
	for actor in list_actors + blank_actors + [carried_actor]:
		if is_instance_valid(actor):
			_screen.release_actor(actor)
	list_actors.clear()
	blank_actors.clear()
	carried_actor = null
	pictures.clear()
	_sheets.clear()

func _show_word(actor: TlcActor, word: int, position: Vector2i) -> void:
	actor.load_sheet(_sheets[word])
	actor.base_position = position
	actor.show_frame(0, 0)
