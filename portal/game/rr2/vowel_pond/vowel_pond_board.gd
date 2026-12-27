class_name Rr2VowelPondBoard
extends RefCounted

enum Face { BLINK, TALK, HAPPY, SAD }

const FACE_SHEETS = [Rr2Assets.VOWEL_POND_FACE_BLINK, Rr2Assets.VOWEL_POND_FACE_TALK, Rr2Assets.VOWEL_POND_FACE_HAPPY, Rr2Assets.VOWEL_POND_FACE_SAD]
const NET_SCOOP_TRACK = 0

var screen: Rr2VowelPondScreen = null
var side_count = 1
var mouse: TlcActor = null
var net: TlcActor = null
var faces: Array[TlcActor] = []
var ears: TlcActor = null
var list_boards: Array[TlcActor] = []
var labels: Array[TlcActor] = []
var blink_labels: Array[TlcActor] = []
var list_words: Array = []
var level_digit: TlcTextLabel = null
var toss: TlcActor = null
var reactions: Array[TlcActor] = []
var complaint: TlcActor = null
var wrong_leave: TlcActor = null
var shore_fish: Array[TlcActor] = []
var gems: Array[TlcActor] = []
var convert: TlcActor = null
var cover: TlcInkRect = null

static func create(owner_screen: Rr2VowelPondScreen, level: int) -> Rr2VowelPondBoard:
	var board = Rr2VowelPondBoard.new()
	board.screen = owner_screen
	board.side_count = 2 if level == Rr2VowelPondRules.PAIR_LEVEL else 1
	board._build(level)
	return board

func face(kind: Face) -> TlcActor:
	return faces[kind]

func rest_face() -> void:
	_hide_faces()
	faces[Face.BLINK].show_still(Rr2Assets.SheetTrack.FIRST)

func shown_face() -> TlcActor:
	for actor in faces:
		if actor.is_active():
			return actor
	return null

func play_face(kind: Face, track: int) -> TlcActor:
	_hide_faces()
	faces[kind].play(track)
	return faces[kind]

func play_side_actor(actor: TlcActor, positions: Array, side: int, track: int) -> TlcActor:
	actor.set_base_position(positions[side - 1])
	actor.play(track)
	return actor

func wipe() -> void:
	for actor in faces + list_boards + labels + blink_labels + shore_fish + gems + [ears, net, mouse]:
		actor.hide_actor()
	for words in list_words:
		for label in words:
			label.visible = false
	if cover == null:
		var ink = screen.darkest_ink_of(Rr2Assets.VOWEL_POND_PLAY_PALETTES[screen.rules.level])
		cover = screen.add_widget(TlcInkRect.create(TlcShellScreen.FULL_SCREEN, ink, true))

func show_all() -> void:
	screen.release_widget(cover)
	cover = null
	var rules = screen.rules
	mouse.show_still(Rr2Assets.SheetTrack.FIRST)
	net.show_still(NET_SCOOP_TRACK)
	rest_face()
	ears.play(Rr2Assets.SheetTrack.FIRST)
	for ii in side_count:
		list_boards[ii].show_still(Rr2Assets.SheetTrack.FIRST)
		labels[ii].show_still(rules.label_track(ii + 1))
	show_lists()
	for ii in shore_fish.size():
		if ii < rules.item_count:
			shore_fish[ii].show_still(Rr2Assets.SheetTrack.FIRST)
	for ii in gems.size():
		if ii < rules.gem_count:
			gems[ii].show_still(Rr2Assets.SheetTrack.FIRST)

func show_lists() -> void:
	var lists = [screen.rules.left_words, screen.rules.right_words]
	for ii in side_count:
		for jj in list_words[ii].size():
			var label: TlcTextLabel = list_words[ii][jj]
			label.visible = jj < lists[ii].size()
			if label.visible:
				label.set_text(lists[ii][jj])

func show_label_blink(count: int, lit: bool) -> void:
	for ii in mini(count, side_count):
		var shown = blink_labels[ii] if lit else labels[ii]
		var hidden = labels[ii] if lit else blink_labels[ii]
		hidden.hide_actor()
		shown.show_still(screen.rules.label_track(ii + 1))

func add_shore_fish(first: int, count: int) -> void:
	for ii in range(first, mini(count, shore_fish.size())):
		shore_fish[ii].play(Rr2Assets.SheetTrack.FIRST)

func hide_shore_fish() -> void:
	for actor in shore_fish:
		actor.hide_actor()

func tick(ears_move: bool) -> void:
	if ears_move and ears.is_active() and ears.state == TlcActor.ActorState.HELD:
		ears.play(Rr2Assets.SheetTrack.FIRST)

func _hide_faces() -> void:
	for actor in faces:
		actor.hide_actor()

func _build(level: int) -> void:
	mouse = _actor(Rr2Assets.VOWEL_POND_MOUSE, Rr2Assets.VOWEL_POND_MOUSE_LAYER, Rr2Assets.VOWEL_POND_MOUSE_POSITION)
	net = _actor(Rr2Assets.VOWEL_POND_NET, Rr2Assets.VOWEL_POND_NET_LAYER, Rr2Assets.VOWEL_POND_NET_POSITION)
	for kind in FACE_SHEETS.size():
		var layer = Rr2Assets.VOWEL_POND_FACE_TALK_LAYER if kind == Face.TALK else Rr2Assets.VOWEL_POND_FACE_LAYER
		faces.append(_actor(FACE_SHEETS[kind], layer, Rr2Assets.VOWEL_POND_FACE_POSITION))
	ears = _actor(Rr2Assets.VOWEL_POND_EARS, Rr2Assets.VOWEL_POND_EARS_LAYER, Rr2Assets.VOWEL_POND_EARS_POSITION)
	for ii in side_count:
		list_boards.append(_actor(Rr2Assets.VOWEL_POND_LIST_BOARDS[ii], Rr2Assets.VOWEL_POND_LIST_BOARD_LAYER, Rr2Assets.VOWEL_POND_LIST_BOARD_POSITIONS[ii]))
		labels.append(_actor(Rr2Assets.VOWEL_POND_LABELS[ii], Rr2Assets.VOWEL_POND_LABEL_LAYER, Rr2Assets.VOWEL_POND_LABEL_POSITIONS[ii]))
		blink_labels.append(_actor(Rr2Assets.VOWEL_POND_LABEL_BLINKS[ii], Rr2Assets.VOWEL_POND_LABEL_LAYER, Rr2Assets.VOWEL_POND_LABEL_POSITIONS[ii]))
		list_words.append(_build_list(ii))
	level_digit = screen.create_text_label(Rr2Assets.VOWEL_POND_FONT, str(level + 1), Rr2Assets.VOWEL_POND_INK, Rr2Assets.VOWEL_POND_LEVEL_DIGIT_POSITION)
	toss = _effect_actor(Rr2Assets.VOWEL_POND_TOSS, Rr2Assets.VOWEL_POND_TOSS_LAYER, Rr2Assets.VOWEL_POND_TOSS_POSITIONS[0])
	for ii in Rr2Assets.VOWEL_POND_REACTIONS.size():
		reactions.append(_effect_actor(Rr2Assets.VOWEL_POND_REACTIONS[ii], Rr2Assets.VOWEL_POND_REACTION_LAYER, Rr2Assets.VOWEL_POND_REACTION_POSITIONS[ii][0]))
	complaint = _effect_actor(Rr2Assets.VOWEL_POND_COMPLAINT, Rr2Assets.VOWEL_POND_REACTION_LAYER, Rr2Assets.VOWEL_POND_COMPLAINT_POSITIONS[0])
	wrong_leave = _effect_actor(Rr2Assets.VOWEL_POND_WRONG_LEAVE, Rr2Assets.VOWEL_POND_REACTION_LAYER, Rr2Assets.VOWEL_POND_WRONG_LEAVE_POSITIONS[0])
	for point in Rr2Assets.VOWEL_POND_SHORE_FISH_POSITIONS:
		shore_fish.append(_effect_actor(Rr2Assets.VOWEL_POND_SHORE_FISH, Rr2Assets.VOWEL_POND_SHORE_FISH_LAYER, point))
	for point in Rr2Assets.VOWEL_POND_GEM_POSITIONS:
		gems.append(_actor(Rr2Assets.VOWEL_POND_GEM, Rr2Assets.VOWEL_POND_GEM_LAYER, point))
	convert = _effect_actor(Rr2Assets.VOWEL_POND_CONVERT, Rr2Assets.VOWEL_POND_CONVERT_LAYER, Rr2Assets.VOWEL_POND_CONVERT_POSITION)

func _build_list(side_index: int) -> Array[TlcTextLabel]:
	var words: Array[TlcTextLabel] = []
	for ii in Rr2Assets.VOWEL_POND_LIST_SIZE:
		var point = Vector2i(Rr2Assets.VOWEL_POND_LIST_CENTERS[side_index], Rr2Assets.VOWEL_POND_LIST_BOTTOM - Rr2Assets.VOWEL_POND_LIST_STRIDES[side_index] * ii)
		var label = screen.create_text_label(Rr2Assets.VOWEL_POND_LIST_FONT, "", Rr2Assets.VOWEL_POND_INK, point, TlcTextLabel.Alignment.CENTER)
		label.visible = false
		words.append(label)
	return words

func _actor(sheet_key: String, layer: int, base_position: Vector2i) -> TlcActor:
	return screen.create_placed_actor(sheet_key, layer, base_position)

func _effect_actor(sheet_key: String, layer: int, base_position: Vector2i) -> TlcActor:
	var actor = _actor(sheet_key, layer, base_position)
	actor.screen_callback.connect(screen.on_sheet_callback)
	return actor
