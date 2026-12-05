class_name LabelBoard
extends RefCounted

const CRATE_LAYER = 5
const PICTURE_LAYER = 5
const CRATE_HIGHLIGHT_LAYER = 10
const CURSOR_LAYER = 15
const CAN_LAYER = 25
const PICTURE_EFFECT_PRIORITY = 5

var screen: Rr1Screen = null
var rules: LabelRules = null
var font: TlcBitmapFont = null
var crates: Array[TlcActor] = []
var crate_labels: Array = []
var pictures: Array = []
var cans: Array = []
var can_labels: Array = []
var can_texts: Array[String] = []
var lit_can = LabelRules.NONE
var crate_highlight: TlcActor = null
var cursor: TlcActor = null
var monitor_highlight: TlcActor = null

static func create(board_screen: Rr1Screen) -> LabelBoard:
	var board = LabelBoard.new()
	board.screen = board_screen
	board.font = board_screen.stage.pack.font(Rr1Assets.WORD_FONT)
	if board.font == null:
		push_error("LabelBoard: font " + Rr1Assets.WORD_FONT + " is not in the pack")
	for word_index in LabelRules.WORD_COUNT:
		board.crates.append(board_screen.create_actor(Rr1Assets.LABEL_CRATES, CRATE_LAYER))
		board.crate_labels.append([])
		board.pictures.append(null)
	board.crate_highlight = board_screen.create_actor(Rr1Assets.LABEL_CRATE_HIGHLIGHT, CRATE_HIGHLIGHT_LAYER)
	board.cursor = board_screen.create_actor(Rr1Assets.LABEL_SLOT_CURSOR, CURSOR_LAYER)
	board.monitor_highlight = board_screen.create_actor(Rr1Assets.LABEL_MONITOR_HIGHLIGHT, CURSOR_LAYER)
	return board

static func word_x(word_index: int) -> int:
	return word_index * Rr1Assets.LABEL_WORD_STRIDE

static func slot_rect(word_index: int, letter_index: int) -> Rect2i:
	var left = Rr1Assets.LABEL_SLOT_ORIGIN.x + word_x(word_index) + Rr1Assets.LABEL_SLOT_OFFSETS[letter_index]
	return Rect2i(left, Rr1Assets.LABEL_SLOT_ORIGIN.y, Rr1Assets.LABEL_SLOT_WIDTHS[letter_index], Rr1Assets.LABEL_SLOT_HEIGHT)

static func monitor_rect(word_index: int) -> Rect2i:
	return Rect2i(Rr1Assets.LABEL_MONITOR_HOTSPOT.position + Vector2i(word_x(word_index), 0), Rr1Assets.LABEL_MONITOR_HOTSPOT.size)

static func can_position(can_index: int) -> Vector2i:
	return Vector2i(Rr1Assets.LABEL_PAINT_CAN_X[can_index], Rr1Assets.LABEL_PAINT_CAN_Y)

static func can_rect(can_index: int) -> Rect2i:
	return Rect2i(can_position(can_index), Rr1Assets.LABEL_PAINT_CAN_HOTSPOT_SIZE)

static func picture_position(word_index: int) -> Vector2i:
	return Rr1Assets.LABEL_PICTURE_ORIGIN + Vector2i(word_x(word_index), 0)

static func cursor_position(word_index: int, letter_index: int) -> Vector2i:
	return Rr1Assets.LABEL_SLOT_CURSOR_ORIGIN + Vector2i(word_x(word_index) + Rr1Assets.LABEL_SLOT_OFFSETS[letter_index], 0)

func ink() -> int:
	return Rr1Assets.LABEL_LETTER_INKS[rules.paint_color] if rules != null else Rr1Assets.LABEL_LETTER_INKS[0]

func deal(round_rules: LabelRules, sliding: bool) -> void:
	rules = round_rules
	lit_can = LabelRules.NONE
	hide_crate_highlight()
	hide_cursor()
	hide_monitor_highlight()
	release_cans()
	for word_index in LabelRules.WORD_COUNT:
		screen.release_actor(pictures[word_index])
		pictures[word_index] = null
		for label in crate_labels[word_index]:
			label.free()
		crate_labels[word_index] = []
		var crate = crates[word_index]
		crate.hide_actor()
		if sliding:
			crate.play(Rr1Assets.LabelCratesTrack.FIRST_SLIDING + word_index)
		else:
			crate.show_still(Rr1Assets.LabelCratesTrack.SINGLE_FIRST + word_index)
		if word_index < rules.records.size():
			_create_crate_letters(word_index)
			_create_picture(word_index)
	set_crate_letters_visible(not sliding)
	for can_index in rules.can_count():
		_create_can(can_index)

func crate(word_index: int) -> TlcActor:
	return crates[word_index]

func picture(word_index: int) -> TlcActor:
	return pictures[word_index]

func can(can_index: int) -> TlcActor:
	return cans[can_index] if can_index >= 0 and can_index < cans.size() else null

func can_count() -> int:
	return cans.size()

func can_text(can_index: int) -> String:
	return can_texts[can_index] if can_index >= 0 and can_index < can_texts.size() else LabelRules.EMPTY_CAN

func crate_text(word_index: int) -> String:
	return "".join(crate_labels[word_index].map(func(label): return label.text))

func crate_letter_label(word_index: int, letter_index: int) -> TlcTextLabel:
	var labels: Array = crate_labels[word_index]
	return labels[letter_index] if letter_index < labels.size() else null

func can_label(can_index: int) -> TlcTextLabel:
	return can_labels[can_index] if can_index >= 0 and can_index < can_labels.size() else null

func set_crate_letters_visible(visible: bool) -> void:
	for labels in crate_labels:
		for label in labels:
			label.visible = visible

func show_pictures() -> void:
	for picture_actor in pictures:
		if picture_actor != null:
			picture_actor.show_still(Rr1Assets.SheetTrack.FIRST)

func set_slot_text(word_index: int, letter_index: int, text: String) -> void:
	var label = crate_letter_label(word_index, letter_index)
	if label == null:
		return
	label.set_text(text)
	label.place(_crate_letter_point(word_index, letter_index, text))

func refresh_slot(word_index: int, letter_index: int) -> void:
	set_slot_text(word_index, letter_index, rules.slot_text(word_index, letter_index))

func set_can_text(can_index: int, text: String) -> void:
	if can_index < 0 or can_index >= can_texts.size():
		return
	can_texts[can_index] = text
	var label: TlcTextLabel = can_labels[can_index]
	if label != null:
		label.set_text(text)
		label.place(_can_letter_point(can_index, text))

func light_can(can_index: int) -> void:
	unlight_can()
	lit_can = can_index
	var label = can_label(can_index)
	if label != null:
		label.set_ink(Rr1Assets.LABEL_HINT_CAN_INK)

func unlight_can() -> void:
	var label = can_label(lit_can)
	if label != null:
		label.set_ink(ink())
	lit_can = LabelRules.NONE

func release_cans() -> void:
	for can_actor in cans:
		screen.release_actor(can_actor)
	cans.clear()
	can_labels.clear()
	can_texts.clear()
	lit_can = LabelRules.NONE

func show_crate_highlight(word_index: int) -> void:
	crate_highlight.hide_actor()
	crate_highlight.play(word_index)

func hide_crate_highlight() -> void:
	crate_highlight.hide_actor()

func is_crate_highlighted(word_index: int) -> bool:
	return crate_highlight.is_active() and crate_highlight.track_index == word_index

func show_cursor(word_index: int, letter_index: int) -> void:
	cursor.set_base_position(cursor_position(word_index, letter_index))
	cursor.play(Rr1Assets.SheetTrack.FIRST)

func hide_cursor() -> void:
	cursor.hide_actor()

func show_monitor_highlight(word_index: int, layer: int) -> void:
	monitor_highlight.hide_actor()
	monitor_highlight.layer = screen.layer_base + layer
	monitor_highlight.play(word_index)

func hide_monitor_highlight() -> void:
	monitor_highlight.hide_actor()

func animate_picture(word_index: int) -> TlcActor:
	var picture_actor: TlcActor = pictures[word_index]
	if picture_actor != null:
		picture_actor.resume()
	return picture_actor

func _create_crate_letters(word_index: int) -> void:
	if font == null:
		return
	var labels: Array = []
	for letter_index in LabelRules.LETTER_COUNT:
		var text = rules.slot_text(word_index, letter_index)
		var label = TlcTextLabel.create(font, text, ink(), Vector2i.ZERO)
		label.place(_crate_letter_point(word_index, letter_index, text))
		crates[word_index].add_child(label)
		labels.append(label)
	crate_labels[word_index] = labels

func _create_picture(word_index: int) -> void:
	var record: Dictionary = rules.records[word_index]
	var picture_actor = screen.create_placed_actor(Rr1Words.picture_sheet(record), PICTURE_LAYER, picture_position(word_index))
	if picture_actor != null:
		picture_actor.screen_callback.connect(_on_picture_callback.bind(record))
	pictures[word_index] = picture_actor

func _create_can(can_index: int) -> void:
	var can_actor = screen.create_placed_actor(Rr1Assets.LABEL_PAINT_CAN, CAN_LAYER, can_position(can_index))
	cans.append(can_actor)
	var text = rules.can_letter(can_index)
	can_texts.append(text)
	if can_actor == null:
		can_labels.append(null)
		return
	can_actor.show_still(rules.paint_color)
	if font == null:
		can_labels.append(null)
		return
	var label = TlcTextLabel.create(font, text, ink(), Vector2i.ZERO)
	label.place(_can_letter_point(can_index, text))
	can_actor.add_child(label)
	can_labels.append(label)

func _crate_letter_point(word_index: int, letter_index: int, text: String) -> Vector2i:
	var slot = slot_rect(word_index, letter_index)
	return Vector2i(slot.position.x + (slot.size.x - _measure(text)) / 2, Rr1Assets.LABEL_CRATE_LETTER_BASELINE)

func _can_letter_point(can_index: int, text: String) -> Vector2i:
	var left = Rr1Assets.LABEL_PAINT_CAN_X[can_index] + Rr1Assets.LABEL_CAN_LETTER_OFFSET
	return Vector2i(left + (Rr1Assets.LABEL_CAN_LETTER_WIDTH - _measure(text)) / 2, Rr1Assets.LABEL_CAN_LETTER_BASELINE)

func _measure(text: String) -> int:
	return font.measure(text) if font != null else 0

func _on_picture_callback(code: int, event: TlcAnimationEvent, record: Dictionary) -> void:
	if Rr1Assets.word_picture_callback_record(code) < 0:
		return
	var channel = screen.sound_channel()
	if channel == null:
		return
	if channel.is_playing():
		channel.stop()
	if event.offset_x < Rr1Words.picture_effect_count(record):
		channel.play(Rr1Words.picture_effect(record, event.offset_x), PICTURE_EFFECT_PRIORITY, TlcSoundChannel.Category.EFFECT)
