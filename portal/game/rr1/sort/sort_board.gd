class_name SortBoard
extends RefCounted

const SIGN_LAYER = 2
const TRASH_CAN_LAYER = 2
const GO_LAYER = 2
const CONVEYOR_LAYER = 6
const CHUTE_LAYER = 8
const CRATE_LAYER = 10
const BOX_LAYER = 10
const GEARS_LAYER = 11
const MAT_LAYER = 11
const MAT_HEAD_STILL_LAYER = 11
const MAT_HEAD_TALKING_LAYER = 12
const MAT_HEAD_DONE_LAYER = 12
const LEVER_LAYER = 12
const POINTER_LAYER = 12
const BODY_LAYER = 13
const HEAD_LAYER = 14
const BANNER_LAYER = 20
const PLAY_BUTTON_LAYER = 20
const KEEP_BOX_COUNT = 5
const CRATE_TEXT_OFFSET = Vector2i(5, 0)
const SIGN_TEXT_OFFSET = Vector2i(0, -3)
const HELP_BASELINE_OFFSET = 14
const DROP_TEXT_EVENT_LIMIT = 4
const FIRST_TRACK = Rr1Assets.SheetTrack.FIRST

var screen: Rr1Screen = null
var trash_can: TlcActor = null
var sign: TlcActor = null
var go_button: TlcActor = null
var conveyor: TlcActor = null
var chute: TlcActor = null
var arriving: TlcActor = null
var pushed: TlcActor = null
var dropping: TlcActor = null
var keep_boxes: Array[TlcActor] = []
var tray_boxes: Array[TlcActor] = []
var gears: TlcActor = null
var mat: TlcActor = null
var mat_head: TlcActor = null
var lever: TlcActor = null
var pointer: TlcActor = null
var idle_body: TlcActor = null
var head: TlcActor = null
var gesture_body: TlcActor = null
var low_head: TlcActor = null
var banners: Array[TlcActor] = []
var play_button: TlcActor = null
var sign_label: TlcTextLabel = null
var crate_label: TlcTextLabel = null
var help_labels: Array[TlcTextLabel] = []
var keep_labels: Array[TlcTextLabel] = []
var tray_labels: Array[TlcTextLabel] = []
var ink_rects: Array[TlcInkRect] = []
var help_colors = false
var pushed_word = ""

static func create(board_screen: Rr1Screen, on_callback: Callable) -> SortBoard:
	var board = SortBoard.new()
	board.screen = board_screen
	board._build(on_callback)
	return board

func _build(on_callback: Callable) -> void:
	trash_can = _still(Rr1Assets.SORT_TRASH_CAN, TRASH_CAN_LAYER, Vector2i.ZERO)
	sign = _hidden(Rr1Assets.SORT_WORD_CARD, SIGN_LAYER, Vector2i.ZERO)
	go_button = _still(Rr1Assets.SORT_GO_BUTTON, GO_LAYER, Rr1Assets.SORT_GO_BUTTON_POSITION)
	conveyor = _still(Rr1Assets.SORT_CONVEYOR, CONVEYOR_LAYER, Vector2i.ZERO)
	chute = _still(Rr1Assets.SORT_CHUTES, CHUTE_LAYER, Vector2i.ZERO)
	arriving = _hidden(Rr1Assets.SORT_WORD_BOX_ARRIVING, CRATE_LAYER, Rr1Assets.SORT_ARRIVING_POSITION)
	pushed = _hidden(Rr1Assets.SORT_WORD_BOX, CRATE_LAYER, Rr1Assets.SORT_CRATE_POSITION)
	dropping = _hidden(Rr1Assets.SORT_WORD_BOX_DROP, CRATE_LAYER, Rr1Assets.SORT_CRATE_POSITION)
	for ii in KEEP_BOX_COUNT:
		keep_boxes.append(_hidden(Rr1Assets.SORT_BIN_BOXES, BOX_LAYER, Rr1Assets.SORT_KEEP_BOX_POSITION))
		var tray_position = Rr1Assets.SORT_TRAY_BOX_FIRST + Vector2i(0, Rr1Assets.SORT_TRAY_BOX_STEP_Y * ii)
		tray_boxes.append(_hidden(Rr1Assets.SORT_WORD_BOX, BOX_LAYER, tray_position))
	gears = _still(Rr1Assets.SORT_MACHINE_GEARS, GEARS_LAYER, Rr1Assets.SORT_GEARS_POSITION)
	mat = _still(Rr1Assets.SORT_MAT_ON_SHELF, MAT_LAYER, Rr1Assets.SORT_MAT_POSITION)
	mat_head = _still(Rr1Assets.SORT_MAT_TALKING_HEAD, MAT_HEAD_STILL_LAYER, Rr1Assets.SORT_MAT_HEAD_POSITION)
	lever = _hidden(Rr1Assets.SORT_RABBIT_LEVER, LEVER_LAYER, Rr1Assets.SORT_RABBIT_LEVER_POSITION)
	lever.play(FIRST_TRACK)
	pointer = _hidden(Rr1Assets.SORT_POINTER_HAND, POINTER_LAYER, Vector2i.ZERO)
	idle_body = _hidden(Rr1Assets.SORT_RABBIT_IDLE_BODY, BODY_LAYER, Rr1Assets.SORT_RABBIT_IDLE_BODY_POSITION)
	head = _hidden(Rr1Assets.SORT_RABBIT_TALKING_HEAD, HEAD_LAYER, Rr1Assets.SORT_RABBIT_HEAD_POSITION)
	head.reset_when_sound_idle = true
	gesture_body = _hidden(Rr1Assets.SORT_RABBIT_BODY, BODY_LAYER, Rr1Assets.SORT_RABBIT_LEVER_POSITION)
	low_head = _hidden(Rr1Assets.SORT_RABBIT_TALKING_HEAD_LOW, HEAD_LAYER, Rr1Assets.SORT_RABBIT_LOW_HEAD_POSITION)
	low_head.reset_when_sound_idle = true
	for banner_key in Rr1Assets.SORT_LETTER_BANNERS:
		banners.append(_hidden(banner_key, BANNER_LAYER, Rr1Assets.SORT_BANNER_POSITION))
	play_button = _hidden(Rr1Assets.DEMO_PLAY_GAME_BUTTON, PLAY_BUTTON_LAYER, Rr1Assets.DEMO_PLAY_GAME_BUTTON_ACTIVITY_POSITION)
	for actor in [lever, pushed] + tray_boxes + banners:
		actor.screen_callback.connect(on_callback)
	sign_label = _label(Rr1Assets.SORT_MATCH_INK, TlcTextLabel.Alignment.CENTER)
	crate_label = _label(Rr1Assets.SORT_WORD_INK, TlcTextLabel.Alignment.CENTER)
	for ii in SortRules.WORD_LENGTH:
		help_labels.append(_label(Rr1Assets.SORT_WORD_INK, TlcTextLabel.Alignment.LEFT))
	for ii in KEEP_BOX_COUNT:
		keep_labels.append(_label(Rr1Assets.SORT_WORD_INK, TlcTextLabel.Alignment.CENTER))
		tray_labels.append(_label(Rr1Assets.SORT_WORD_INK, TlcTextLabel.Alignment.CENTER))

func _hidden(sheet_key: String, layer: int, base_position: Vector2i) -> TlcActor:
	return screen.create_placed_actor(sheet_key, layer, base_position)

func _still(sheet_key: String, layer: int, base_position: Vector2i) -> TlcActor:
	var actor = _hidden(sheet_key, layer, base_position)
	actor.show_still(FIRST_TRACK)
	return actor

func _label(ink: int, alignment: TlcTextLabel.Alignment) -> TlcTextLabel:
	var label = screen.create_text_label(Rr1Assets.WORD_FONT, "", ink, Vector2i.ZERO, alignment)
	label.visible = false
	return label

func set_layer(actor: TlcActor, layer: int) -> void:
	actor.layer = screen.layer_base + layer

func add_ink_rect(rect: Rect2i, ink: int, filled: bool) -> TlcInkRect:
	var shape = TlcInkRect.create(rect, ink, filled)
	screen.stage.text_layer.add_child(shape)
	ink_rects.append(shape)
	return shape

func remove_ink_rect(shape: TlcInkRect) -> void:
	if shape == null or not ink_rects.has(shape):
		return
	ink_rects.erase(shape)
	shape.get_parent().remove_child(shape)
	shape.free()

func release_ink_rects() -> void:
	for shape in ink_rects.duplicate():
		remove_ink_rect(shape)

func rabbit_talks() -> void:
	lever.hide_actor()
	gesture_body.hide_actor()
	low_head.hide_actor()
	set_layer(idle_body, BODY_LAYER)
	idle_body.show_still(FIRST_TRACK)
	set_layer(head, HEAD_LAYER)
	head.show_still(FIRST_TRACK)

func head_still() -> void:
	head.show_still(FIRST_TRACK)

func rabbit_stops_talking() -> void:
	idle_body.hide_actor()
	head.hide_actor()
	set_layer(lever, LEVER_LAYER)
	lever.play(FIRST_TRACK)

func mat_talks() -> void:
	set_layer(mat_head, MAT_HEAD_TALKING_LAYER)
	mat_head.play(FIRST_TRACK)

func mat_head_still() -> void:
	set_layer(mat_head, MAT_HEAD_DONE_LAYER)
	mat_head.show_still(FIRST_TRACK)

func show_gesturing_rabbit() -> void:
	lever.hide_actor()
	set_layer(gesture_body, BODY_LAYER)
	gesture_body.play(FIRST_TRACK)

func low_rabbit_talks() -> void:
	if not gesture_body.is_active():
		show_gesturing_rabbit()
	low_head.play(FIRST_TRACK)

func go_off() -> void:
	go_button.show_still(Rr1Assets.SORT_GO_OFF_TRACK)

func go_lit() -> void:
	go_button.show_still(Rr1Assets.SORT_GO_LIT_TRACK)

func is_go_lit() -> bool:
	return go_button.track_index == Rr1Assets.SORT_GO_LIT_TRACK

func show_sign() -> void:
	sign.show_still(FIRST_TRACK)

func hide_crates() -> void:
	arriving.hide_actor()
	pushed.hide_actor()
	dropping.hide_actor()
	pointer.hide_actor()

func close_chute() -> void:
	chute.show_still(FIRST_TRACK)

func hide_keep_stack() -> void:
	for box in keep_boxes:
		box.hide_actor()

func shown_keep_boxes() -> int:
	return keep_boxes.filter(func(box): return box.is_active()).size()

func open_tray(count: int) -> void:
	trash_can.hide_actor()
	for ii in mini(count, tray_boxes.size()):
		tray_boxes[ii].play(FIRST_TRACK)

func close_tray() -> void:
	for box in tray_boxes:
		box.hide_actor()
	trash_can.show_still(FIRST_TRACK)

func shown_tray_boxes() -> int:
	return tray_boxes.filter(func(box): return box.is_active()).size()

func banner(level: int) -> TlcActor:
	return banners[clampi(level - 1, 0, banners.size() - 1)]

func sync_text(rules: SortRules) -> void:
	_sync_sign(rules)
	_sync_crate(rules)
	for ii in KEEP_BOX_COUNT:
		var kept_entry = rules.kept[ii] if rules != null and ii < rules.kept.size() else null
		var keep_text = rules.words[kept_entry["word_index"]] if kept_entry != null else ""
		var keep_ink = Rr1Assets.SORT_MATCH_INK if kept_entry != null and kept_entry["matched"] else Rr1Assets.SORT_WORD_INK
		_follow(keep_labels[ii], keep_boxes[ii], keep_text, keep_ink, CRATE_TEXT_OFFSET)
		var tray_text = rules.words[rules.trash_mistakes[ii]] if rules != null and ii < rules.trash_mistakes.size() else ""
		_follow(tray_labels[ii], tray_boxes[ii], tray_text, Rr1Assets.SORT_WORD_INK, CRATE_TEXT_OFFSET)

func _sync_sign(rules: SortRules) -> void:
	var text = rules.pattern_text() if rules != null else ""
	_follow(sign_label, sign, text, Rr1Assets.SORT_MATCH_INK, SIGN_TEXT_OFFSET)

func _sync_crate(rules: SortRules) -> void:
	var word = rules.current_word() if rules != null else ""
	var carrier: TlcActor = null
	for actor in [arriving, pushed]:
		if actor.is_active() and not actor.drawn_cels.is_empty():
			carrier = actor
	if dropping.is_active() and not dropping.drawn_cels.is_empty() and dropping.event_index < DROP_TEXT_EVENT_LIMIT:
		carrier = dropping
	var spelled = help_colors and carrier == arriving
	var shown_word = pushed_word if carrier == pushed else word
	_follow(crate_label, carrier if not spelled else null, shown_word, Rr1Assets.SORT_WORD_INK, CRATE_TEXT_OFFSET)
	for label in help_labels:
		label.visible = false
	if spelled and word != "":
		_spell(rules, word, cel_center(arriving))

func _spell(rules: SortRules, word: String, center: Vector2i) -> void:
	var font = crate_label.font
	var letter_x = center.x + CRATE_TEXT_OFFSET.x - font.measure(word) / 2
	var baseline = center.y + HELP_BASELINE_OFFSET
	for ii in mini(word.length(), help_labels.size()):
		var letter = word[ii]
		var ink = Rr1Assets.SORT_WORD_INK
		if ii == rules.pattern_slot:
			ink = Rr1Assets.SORT_MATCH_INK if letter == rules.pattern_letter else Rr1Assets.SORT_MISMATCH_INK
		var label = help_labels[ii]
		label.text = letter
		label.ink = ink
		label.place(Vector2i(letter_x, baseline))
		label.visible = true
		letter_x += font.measure(letter)

func _follow(label: TlcTextLabel, actor: TlcActor, text: String, ink: int, offset: Vector2i) -> void:
	if actor == null or text == "" or not actor.is_active() or actor.drawn_cels.is_empty():
		label.visible = false
		return
	label.text = text
	label.ink = ink
	label.place(cel_center(actor) + offset)
	label.visible = true

static func cel_center(actor: TlcActor) -> Vector2i:
	var drawn: Dictionary = actor.drawn_cels[0]
	return drawn["position"] + actor.sheet.cel_size(drawn["cel"]) / 2
