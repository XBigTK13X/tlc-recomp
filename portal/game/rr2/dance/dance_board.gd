class_name Rr2DanceBoard
extends RefCounted

const BALE_SPOT_PREFIX = "bale_"
const FLOOR_SPOT_PREFIX = "floor_"
const HEN_SPOT = "hen"
const MOUSE_SPOT = "mouse"

var screen: Rr2Screen = null
var hen: TlcActor = null
var mouse: TlcActor = null
var eggs: Array[TlcActor] = []
var basket: TlcActor = null
var drawing: Node2D = null
var signs: Array[Sign] = []
var letters: Array[TlcTextLabel] = []
var level_digit: TlcTextLabel = null
var _font: TlcBitmapFont = null

class Sign:
	extends RefCounted

	var node: Node2D
	var face: TlcInkRect
	var parts: Array[TlcTextLabel] = []

static func create(owner_screen: Rr2Screen) -> Rr2DanceBoard:
	var board = Rr2DanceBoard.new()
	board.screen = owner_screen
	board._build()
	return board

func add_hotspots() -> void:
	for ii in Rr2DanceRules.DANCER_COUNT:
		screen.hotspots.add_rect(BALE_SPOT_PREFIX + str(ii), Rr2Assets.DANCE_BALE_HOTSPOTS[ii])
		screen.hotspots.add_rect(FLOOR_SPOT_PREFIX + str(ii), Rr2Assets.DANCE_FLOOR_HOTSPOTS[ii])
	screen.hotspots.add_rect(HEN_SPOT, Rr2Assets.DANCE_HEN_HOTSPOT)
	screen.hotspots.add_rect(MOUSE_SPOT, Rr2Assets.DANCE_MOUSE_HOTSPOT)

func reset() -> void:
	hen.layer = Rr2Assets.DANCE_HEN_LAYER
	hen.play(Rr2Assets.SheetTrack.FIRST)
	mouse.show_still(Rr2Assets.SheetTrack.FIRST)
	set_signs_shown(true)

func set_signs_shown(shown: bool) -> void:
	for name_sign in signs:
		name_sign.node.visible = shown

func play_eggs(item_count: int) -> void:
	for ii in eggs.size():
		if ii < item_count:
			eggs[ii].play(Rr2Assets.SheetTrack.FIRST)
		else:
			eggs[ii].hide_actor()

func are_eggs_settled(item_count: int) -> bool:
	return eggs.slice(0, item_count).all(func(egg): return egg.state == TlcActor.ActorState.HELD)

func show_level(level: int) -> void:
	level_digit.set_text(str(level + 1))

func show_letters(rules: Rr2DanceRules) -> void:
	var small = rules.uses_small_letters()
	var wanted = rules.board_letters().map(func(letter): return letter.to_lower())
	var baseline = Rr2Assets.DANCE_BOARD_SMALL_BASELINE if small else Rr2Assets.DANCE_BOARD_CAPITAL_BASELINE
	for ii in letters.size():
		var letter: String = Rr2DanceRules.ALPHABET[ii]
		var label = letters[ii]
		label.set_text(letter.to_lower() if small else letter)
		label.set_ink(Rr2Assets.DANCE_HIGHLIGHT_INK if wanted.has(letter.to_lower()) else Rr2Assets.DANCE_TEXT_INK)
		var center = Rr2Assets.DANCE_BOARD_ORIGIN.x + Rr2Assets.DANCE_BOARD_CELL_SPACING * ii + Rr2Assets.DANCE_BOARD_LETTER_CENTER
		label.place(Vector2i(center - label.measure(label.text) / 2, baseline))

func show_signs(rules: Rr2DanceRules) -> void:
	var highlighted = rules.highlighted_letters()
	for ii in rules.dancers.size():
		var dancer = rules.dancers[ii]
		var name_sign = signs[ii]
		var top = Rr2Assets.DANCE_SIGN_BALE_Y if dancer.place == Rr2Dancer.Place.BALE else Rr2Assets.DANCE_SIGN_FLOOR_Y
		name_sign.node.position = Vector2(Rr2Assets.DANCE_SIGN_X[dancer.column], top)
		name_sign.face.ink = Rr2Assets.DANCE_SIGN_SELECTED_INK if ii == rules.selected else Rr2Assets.DANCE_SIGN_FACE_INK
		name_sign.face.refresh()
		_write_name(name_sign, dancer.name, highlighted)
		if dancer.place == Rr2Dancer.Place.HELD:
			drawing.move_child(name_sign.node, -1)

func show_rewards(item_count: int, gem_count: int) -> void:
	for ii in eggs.size():
		if ii < item_count:
			eggs[ii].show_still(Rr2Assets.SheetTrack.FIRST)
		else:
			eggs[ii].hide_actor()
	if gem_count > 0:
		basket.show_still(Rr2Assets.DANCE_BASKET_STILL_TRACKS[gem_count - 1])
	else:
		basket.hide_actor()

func release() -> void:
	if is_instance_valid(drawing):
		drawing.get_parent().remove_child(drawing)
		drawing.free()

func _write_name(name_sign: Sign, dancer_name: String, highlighted: Array[int]) -> void:
	var texts = [dancer_name.substr(0, 1), dancer_name.substr(1, 1), dancer_name.substr(2)]
	var point = Rr2Assets.DANCE_SIGN_TEXT_OFFSET
	for ii in name_sign.parts.size():
		var label = name_sign.parts[ii]
		label.set_text(texts[ii])
		label.set_ink(Rr2Assets.DANCE_HIGHLIGHT_INK if highlighted.has(ii) else Rr2Assets.DANCE_TEXT_INK)
		label.place(point)
		point.x += label.measure(texts[ii])

func _build() -> void:
	_font = screen.stage.pack.font(Rr2Assets.DANCE_FONT)
	drawing = _add_node(screen.stage.background)
	for ii in Rr2DanceRules.ALPHABET.length():
		var cell_origin = Rr2Assets.DANCE_BOARD_ORIGIN + Vector2i(Rr2Assets.DANCE_BOARD_CELL_SPACING * ii, 0)
		_add_rect(drawing, Rect2i(cell_origin, Rr2Assets.DANCE_BOARD_CELL_SIZE), Rr2Assets.DANCE_BOARD_CELL_INK)
		letters.append(_add_label(drawing, cell_origin))
	_add_rect(drawing, Rr2Assets.DANCE_DIGIT_BOX, Rr2Assets.DANCE_DIGIT_BOX_INK)
	level_digit = _add_label(drawing, Rr2Assets.DANCE_DIGIT_POSITION)
	for ii in Rr2DanceRules.DANCER_COUNT:
		var name_sign = Sign.new()
		name_sign.node = _add_node(drawing)
		_add_rect(name_sign.node, Rr2Assets.DANCE_SIGN_FRAME, Rr2Assets.DANCE_SIGN_FRAME_INK)
		name_sign.face = _add_rect(name_sign.node, Rr2Assets.DANCE_SIGN_FACE, Rr2Assets.DANCE_SIGN_FACE_INK)
		for jj in 3:
			name_sign.parts.append(_add_label(name_sign.node, Rr2Assets.DANCE_SIGN_TEXT_OFFSET))
		signs.append(name_sign)
	hen = screen.create_placed_actor(Rr2Assets.DANCE_HEN, Rr2Assets.DANCE_HEN_LAYER, Rr2Assets.DANCE_HEN_POSITION)
	mouse = screen.create_still_actor(Rr2Assets.DANCE_MOUSE, Rr2Assets.DANCE_MOUSE_LAYER, Rr2Assets.DANCE_MOUSE_POSITION)
	for ii in Rr2Assets.DANCE_EGG_COUNT:
		eggs.append(screen.create_placed_actor(Rr2Assets.DANCE_EGG, Rr2Assets.DANCE_EGG_LAYER, Rr2Assets.dance_egg_position(ii)))
	basket = screen.create_placed_actor(Rr2Assets.DANCE_BASKET, Rr2Assets.DANCE_BASKET_LAYER, Rr2Assets.DANCE_BASKET_POSITION)

func _add_node(parent: Node) -> Node2D:
	var node = Node2D.new()
	node.use_parent_material = true
	parent.add_child(node)
	return node

func _add_rect(parent: Node, rect: Rect2i, ink: int) -> TlcInkRect:
	var shape = TlcInkRect.create(rect, ink, true)
	parent.add_child(shape)
	return shape

func _add_label(parent: Node, point: Vector2i) -> TlcTextLabel:
	var label = TlcTextLabel.create(_font, "", Rr2Assets.DANCE_TEXT_INK, point)
	parent.add_child(label)
	return label
