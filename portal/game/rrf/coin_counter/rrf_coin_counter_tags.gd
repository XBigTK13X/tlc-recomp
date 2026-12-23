class_name RrfCoinCounterTags
extends RefCounted

const FIRST_TRACK = 0
const PLAIN_FRAME = 0
const RIM_FRAME = 1
const NO_AMOUNT = -1
const DOLLAR_AMOUNT = 100
const TEN = 10
const GLYPH_GAP = 1

var price_tags: Array[TlcActor] = []
var price_frames: Array[int] = []
var price_amounts: Array[int] = []
var price_glyphs: Array[Array] = []
var paid_tag: TlcActor = null
var paid_frame = PLAIN_FRAME
var paid_amount = NO_AMOUNT
var paid_glyphs: Array = []
var _screen: RrfScreen = null
var _rules: RrfCoinCounterRules = null
var _digits: TlcAnimationSheet = null

static func create(screen: RrfScreen, rules: RrfCoinCounterRules) -> RrfCoinCounterTags:
	var tags = RrfCoinCounterTags.new()
	tags._screen = screen
	tags._rules = rules
	tags._digits = screen.stage.pack.sheet(RrfAssets.COIN_COUNTER_DIGIT_SHEET)
	tags._build()
	return tags

static func glyph_frames(amount: int) -> Array[int]:
	if amount >= DOLLAR_AMOUNT:
		var cents = amount - DOLLAR_AMOUNT
		return [RrfAssets.COIN_COUNTER_GLYPH_DOLLAR, amount / DOLLAR_AMOUNT, RrfAssets.COIN_COUNTER_GLYPH_POINT, cents / TEN, cents % TEN]
	var frames: Array[int] = []
	if amount >= TEN:
		frames.append(amount / TEN)
	frames.append(amount % TEN)
	frames.append(RrfAssets.COIN_COUNTER_GLYPH_CENT)
	return frames

func show_choosing() -> void:
	for stand in price_tags.size():
		var amount = NO_AMOUNT if _rules.is_sold(stand) else _rules.price(stand)
		_show_price(stand, RIM_FRAME, amount)

func show_chosen(chosen_stand: int) -> void:
	for stand in price_tags.size():
		if stand == chosen_stand:
			_show_price(stand, PLAIN_FRAME, _rules.price(stand))
		else:
			_show_price(stand, RIM_FRAME, NO_AMOUNT)

func show_paid(amount: int) -> void:
	paid_frame = RIM_FRAME
	paid_amount = amount
	paid_tag.show_frame(FIRST_TRACK, paid_frame)
	_write(paid_glyphs, paid_tag, amount)

func clear_paid() -> void:
	paid_frame = PLAIN_FRAME
	paid_amount = NO_AMOUNT
	paid_tag.show_frame(FIRST_TRACK, paid_frame)
	_write(paid_glyphs, paid_tag, NO_AMOUNT)

func tag_rect(tag: TlcActor) -> Rect2i:
	var event = tag.sheet.frame_front_cel(FIRST_TRACK, PLAIN_FRAME)
	return Rect2i(tag.base_position + Vector2i(event.offset_x, event.offset_y), tag.sheet.cel_size(event.code))

func glyph_rect(glyph: TlcActor) -> Rect2i:
	var cel: Dictionary = glyph.drawn_cels[0]
	return Rect2i(cel.position, _digits.cel_size(cel.cel))

func _show_price(stand: int, frame: int, amount: int) -> void:
	price_frames[stand] = frame
	price_amounts[stand] = amount
	price_tags[stand].show_frame(FIRST_TRACK, frame)
	_write(price_glyphs[stand], price_tags[stand], amount)

func _write(glyphs: Array, tag: TlcActor, amount: int) -> void:
	for glyph in glyphs:
		_screen.release_actor(glyph)
	glyphs.clear()
	if amount == NO_AMOUNT:
		return
	var frames = glyph_frames(amount)
	var rect = tag_rect(tag)
	var total = 0
	for frame in frames:
		total += _glyph_size(frame).x + GLYPH_GAP
	var zero_height = _glyph_size(0).y
	var bottom = rect.position.y + (rect.size.y - zero_height) / 2 + zero_height
	var left = rect.position.x + (rect.size.x - total) / 2
	for frame in frames:
		var size = _glyph_size(frame)
		var event = _digits.frame_front_cel(FIRST_TRACK, frame)
		var glyph = _screen.create_actor(RrfAssets.COIN_COUNTER_DIGIT_SHEET, RrfAssets.COIN_COUNTER_TAG_LAYER)
		glyph.base_position = Vector2i(left, bottom - size.y) - Vector2i(event.offset_x, event.offset_y)
		glyph.show_frame(FIRST_TRACK, frame)
		glyphs.append(glyph)
		left += size.x + GLYPH_GAP

func _glyph_size(frame: int) -> Vector2i:
	return _digits.cel_size(_digits.frame_front_cel(FIRST_TRACK, frame).code)

func _build() -> void:
	for stand in RrfAssets.COIN_COUNTER_THING_SHEETS.size():
		var tag = _screen.create_actor(RrfAssets.COIN_COUNTER_PRICE_SHEET, RrfAssets.COIN_COUNTER_TAG_BACK_LAYER)
		tag.base_position = Vector2i(0, RrfAssets.COIN_COUNTER_STAND_PITCH * stand)
		price_tags.append(tag)
		price_glyphs.append([])
	price_frames.resize(price_tags.size())
	price_amounts.resize(price_tags.size())
	paid_tag = _screen.create_actor(RrfAssets.COIN_COUNTER_PAID_SHEET, RrfAssets.COIN_COUNTER_TAG_BACK_LAYER)
	clear_paid()
