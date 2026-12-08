class_name Rr2WordMineSign
extends RefCounted

var screen: Rr2Screen
var level: int = 0
var board_actor: TlcActor = null
var picture: TlcActor = null
var level_digit: TlcTextLabel = null
var shown_label: TlcTextLabel = null
var blank_label: TlcTextLabel = null
var rest_label: TlcTextLabel = null
var list_labels: Array[TlcTextLabel] = []

static func create(sign_screen: Rr2Screen, sign_level: int) -> Rr2WordMineSign:
	var word_sign = Rr2WordMineSign.new()
	word_sign.screen = sign_screen
	word_sign.level = sign_level
	word_sign._build()
	return word_sign

func _build() -> void:
	board_actor = screen.create_placed_actor(Rr2Assets.WORD_MINE_SIGN, Rr2Assets.WORD_MINE_SIGN_LAYER, Rr2Assets.WORD_MINE_SIGN_POSITION)
	board_actor.play(Rr2Assets.SheetTrack.FIRST)
	level_digit = _label(Rr2Assets.WORD_MINE_FONT, str(level + 1), Rr2Assets.WORD_MINE_LEVEL_DIGIT_POSITION)
	shown_label = _label(Rr2Assets.WORD_MINE_FONT, "", Vector2i.ZERO)
	blank_label = _label(Rr2Assets.WORD_MINE_FONT, "", Vector2i.ZERO)
	rest_label = _label(Rr2Assets.WORD_MINE_FONT, "", Vector2i.ZERO)
	for ii in Rr2Assets.WORD_MINE_LIST_LENGTH:
		list_labels.append(_label(Rr2Assets.WORD_MINE_LIST_FONT, "", Vector2i.ZERO))

func _label(font_key: String, text: String, point: Vector2i) -> TlcTextLabel:
	return screen.create_text_label(font_key, text, Rr2Assets.WORD_MINE_INK, point)

func show_round(word_round: Rr2WordMineRound) -> void:
	if level == Rr2WordMineRules.COMPOUND_LEVEL:
		_show_picture(word_round.target_index)
	show_built(word_round, [])
	show_prompt(word_round, "")

func show_prompt(word_round: Rr2WordMineRound, typed: String) -> void:
	_set_ink(Rr2Assets.WORD_MINE_INK)
	if not board_actor.is_active() or board_actor.state == TlcActor.ActorState.IDLE:
		board_actor.play(Rr2Assets.SheetTrack.FIRST)
	if level == Rr2WordMineRules.TYPING_LEVEL:
		_show_typed(word_round, typed)
	else:
		_arrange(word_round, Rr2Assets.WORD_MINE_BLANK)

func show_filled(word_round: Rr2WordMineRound, chosen: String) -> void:
	_set_ink(Rr2Assets.WORD_MINE_INK)
	board_actor.show_still(Rr2Assets.SheetTrack.FIRST)
	if level == Rr2WordMineRules.TYPING_LEVEL:
		_show_typed(word_round, chosen)
	else:
		_arrange(word_round, chosen)

func highlight() -> void:
	_set_ink(Rr2Assets.WORD_MINE_HIGHLIGHT_INK)

func _set_ink(ink: int) -> void:
	for label in [shown_label, blank_label, rest_label]:
		label.set_ink(ink)

func show_built(word_round: Rr2WordMineRound, parts: Array) -> void:
	for ii in list_labels.size():
		var text = ""
		if level != Rr2WordMineRules.COMPOUND_LEVEL and ii < parts.size():
			text = parts[ii] + word_round.shown if level == Rr2WordMineRules.SUFFIX_LEVEL else word_round.shown + parts[ii]
		var label = list_labels[ii]
		var start_x = Rr2Assets.WORD_MINE_SIGN_PREFIX_X
		if level == Rr2WordMineRules.SUFFIX_LEVEL:
			start_x = Rr2Assets.WORD_MINE_SIGN_SUFFIX_X - label.measure(text)
		_write(label, text, Vector2i(start_x, Rr2Assets.WORD_MINE_LIST_Y - Rr2Assets.WORD_MINE_LIST_STEP * ii))

func set_visible(shown: bool) -> void:
	var nodes: Array = [board_actor, level_digit, shown_label, blank_label, rest_label] + list_labels
	if picture != null:
		nodes.append(picture)
	for node in nodes:
		node.visible = shown

func _arrange(word_round: Rr2WordMineRound, filling: String) -> void:
	var shown = word_round.shown
	var shown_x = 0
	var filling_x = 0
	match level:
		Rr2WordMineRules.COMPOUND_LEVEL:
			if word_round.blank_first:
				filling_x = Rr2Assets.WORD_MINE_SIGN_COMPOUND_X - blank_label.measure(filling)
				shown_x = Rr2Assets.WORD_MINE_SIGN_COMPOUND_X
			else:
				shown_x = Rr2Assets.WORD_MINE_SIGN_COMPOUND_X - shown_label.measure(shown)
				filling_x = Rr2Assets.WORD_MINE_SIGN_COMPOUND_X
		Rr2WordMineRules.PREFIX_LEVEL:
			shown_x = Rr2Assets.WORD_MINE_SIGN_PREFIX_X
			filling_x = shown_x + shown_label.measure(shown)
		Rr2WordMineRules.SUFFIX_LEVEL:
			shown_x = Rr2Assets.WORD_MINE_SIGN_SUFFIX_X - shown_label.measure(shown)
			filling_x = shown_x - blank_label.measure(filling)
	_write(shown_label, shown, Vector2i(shown_x, Rr2Assets.WORD_MINE_SIGN_Y))
	_write(blank_label, filling, Vector2i(filling_x, Rr2Assets.WORD_MINE_SIGN_Y))
	_write(rest_label, "", Vector2i.ZERO)

func _show_typed(word_round: Rr2WordMineRound, typed: String) -> void:
	var typed_x = Rr2Assets.WORD_MINE_SIGN_PREFIX_X + shown_label.measure(word_round.shown)
	var rest_x = typed_x + blank_label.measure(typed)
	_write(shown_label, word_round.shown, Vector2i(Rr2Assets.WORD_MINE_SIGN_PREFIX_X, Rr2Assets.WORD_MINE_SIGN_Y))
	_write(blank_label, typed, Vector2i(typed_x, Rr2Assets.WORD_MINE_SIGN_Y))
	_write(rest_label, Rr2Assets.WORD_MINE_TYPING_BLANKS[word_round.max_letters][typed.length()], Vector2i(rest_x, Rr2Assets.WORD_MINE_SIGN_Y))

func _write(label: TlcTextLabel, text: String, point: Vector2i) -> void:
	label.anchor_point = point
	label.set_text(text)

func _show_picture(pair_index: int) -> void:
	screen.release_actor(picture)
	var shift = Vector2i(Rr2Assets.WORD_MINE_PICTURE_SHIFTS.get(pair_index, 0), 0)
	picture = screen.create_still_actor(Rr2Assets.word_mine_picture(pair_index), Rr2Assets.WORD_MINE_PICTURE_LAYER, Rr2Assets.WORD_MINE_PICTURE_POSITION + shift)
	picture.step()
