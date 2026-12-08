class_name Rr2MatchBoard
extends RefCounted

const CARD_SPOT_PREFIX = "card_"
const SIGN_SPOT = "sign"
const RABBIT_SPOT = "rabbit"
const MOUSE_SPOT = "mouse"
const CURSOR_ROW_LAYER = 2
const SNAILS_PER_PAIR = 2

var screen: Rr2Screen = null
var cursor: TlcActor = null
var kind_sign: TlcActor = null
var mouse: TlcActor = null
var snails: Array[TlcActor] = []
var wheelbarrow: TlcActor = null
var level_digit: TlcTextLabel = null

static func create(owner_screen: Rr2Screen) -> Rr2MatchBoard:
	var board = Rr2MatchBoard.new()
	board.screen = owner_screen
	board._build()
	return board

static func card_rect(card_index: int) -> Rect2i:
	return Rect2i(Rr2Assets.MATCH_MOLE_ORIGIN + Rr2Assets.match_card_offset(card_index), Rr2Assets.MATCH_CARD_SIZE)

func add_hotspots() -> void:
	for ii in Rr2MatchRules.CARD_COUNT:
		screen.hotspots.add_rect(CARD_SPOT_PREFIX + str(ii), card_rect(ii))
	screen.hotspots.add_rect(RABBIT_SPOT, Rr2Assets.MATCH_RABBIT_HOTSPOT)
	screen.hotspots.add_rect(SIGN_SPOT, Rr2Assets.MATCH_SIGN_HOTSPOT)
	screen.hotspots.add_rect(MOUSE_SPOT, Rr2Assets.MATCH_MOUSE_HOTSPOT)

func show_level(level: int) -> void:
	kind_sign.show_still(level)
	level_digit.set_text(str(level + 1))

func set_cursor(card_index: int) -> void:
	cursor.layer = card_index / Rr2MatchRules.COLUMNS + CURSOR_ROW_LAYER
	cursor.set_base_position(Rr2Assets.MATCH_CURSOR_ORIGIN + Rr2Assets.match_card_offset(card_index))
	cursor.show_still(Rr2Assets.SheetTrack.FIRST)

func show_rewards(item_count: int, gem_count: int) -> void:
	for ii in snails.size():
		if ii < item_count / SNAILS_PER_PAIR:
			snails[ii].show_still(Rr2Assets.SheetTrack.FIRST)
		else:
			snails[ii].hide_actor()
	var track: int = Rr2Assets.MATCH_WHEELBARROW_STILL_TRACKS[gem_count]
	if track < 0:
		wheelbarrow.hide_actor()
	else:
		wheelbarrow.show_still(track)

func animate_snails(item_count: int) -> void:
	for ii in item_count / SNAILS_PER_PAIR:
		snails[ii].play(Rr2Assets.SheetTrack.FIRST)

func hide_snails() -> void:
	for snail in snails:
		snail.hide_actor()

func _build() -> void:
	cursor = screen.create_placed_actor(Rr2Assets.MATCH_CURSOR, CURSOR_ROW_LAYER, Rr2Assets.MATCH_CURSOR_ORIGIN)
	kind_sign = screen.create_placed_actor(Rr2Assets.MATCH_SIGN, Rr2Assets.MATCH_SIGN_LAYER, Rr2Assets.MATCH_SIGN_POSITION)
	mouse = screen.create_still_actor(Rr2Assets.MATCH_MOUSE, Rr2Assets.MATCH_MOUSE_LAYER, Rr2Assets.MATCH_MOUSE_POSITION)
	for snail_position in Rr2Assets.MATCH_SNAIL_POSITIONS:
		snails.append(screen.create_placed_actor(Rr2Assets.MATCH_SNAILS, Rr2Assets.MATCH_SNAIL_LAYER, snail_position))
	wheelbarrow = screen.create_placed_actor(Rr2Assets.MATCH_WHEELBARROW, Rr2Assets.MATCH_WHEELBARROW_LAYER, Rr2Assets.MATCH_WHEELBARROW_POSITION)
	level_digit = screen.create_text_label(Rr2Assets.MATCH_FONT, "", Rr2Assets.MATCH_DIGIT_INK, Rr2Assets.MATCH_DIGIT_POSITION)
