class_name MatchBoard
extends RefCounted

const DOOR_CLOSED_LAYER = 5
const DOOR_OPEN_LAYERS = [10, 11]
const FACE_LAYER = 3
const PICTURE_LAYER = 4
const PICTURE_ANIMATING_LAYER = 15
const PICTURE_EFFECT_PRIORITY = 5
const SINGLE_EFFECT_LEVEL = 1

var screen: Rr1Screen = null
var rules: MatchRules = null
var doors: Array[TlcActor] = []
var faces: Array = []
var pictures: Array = []
var labels: Array = []
var first_open_slot = MatchRules.NO_SLOT

static func create(board_screen: Rr1Screen) -> MatchBoard:
	var board = MatchBoard.new()
	board.screen = board_screen
	for slot in MatchRules.SLOT_COUNT:
		var door = board_screen.create_placed_actor(Rr1Assets.MATCH_DOOR, DOOR_CLOSED_LAYER, Rr1Assets.MATCH_DOOR_POSITIONS[slot])
		door.attach_sound(Rr1Assets.MATCH_DOOR_SOUND)
		door.show_still(Rr1Assets.SheetTrack.FIRST)
		board.doors.append(door)
		board.faces.append(null)
		board.pictures.append(null)
		board.labels.append(null)
	return board

static func door_rect(slot: int) -> Rect2i:
	return Rect2i(Rr1Assets.MATCH_DOOR_POSITIONS[slot], Rr1Assets.MATCH_DOOR_SIZE)

func deal(round_rules: MatchRules) -> void:
	rules = round_rules
	first_open_slot = MatchRules.NO_SLOT
	for slot in MatchRules.SLOT_COUNT:
		screen.release_actor(pictures[slot])
		screen.release_actor(faces[slot])
		pictures[slot] = null
		faces[slot] = null
		labels[slot] = null
		close(slot)

func door(slot: int) -> TlcActor:
	return doors[slot]

func face(slot: int) -> TlcActor:
	return faces[slot]

func picture(slot: int) -> TlcActor:
	return pictures[slot]

func label(slot: int) -> TlcTextLabel:
	return labels[slot]

func open(slot: int, opener: int) -> void:
	var card = rules.card_at(slot)
	if card == null:
		return
	if opener == 0:
		first_open_slot = slot
	var door_actor = doors[slot]
	door_actor.layer = DOOR_OPEN_LAYERS[opener]
	door_actor.resume()
	var face_actor = _face(slot)
	if not face_actor.is_active():
		face_actor.play(Rr1Assets.SheetTrack.FIRST)
	if card.has_picture():
		var picture_actor = _picture(slot, card)
		if picture_actor != null and not picture_actor.is_active():
			picture_actor.layer = PICTURE_LAYER
			picture_actor.show_still(Rr1Assets.SheetTrack.FIRST)
	else:
		var text_label = _label(slot, card)
		if text_label != null:
			text_label.visible = true

func close(slot: int) -> void:
	var door_actor = doors[slot]
	door_actor.layer = DOOR_CLOSED_LAYER
	door_actor.show_still(Rr1Assets.SheetTrack.FIRST)

func remove(slot: int) -> void:
	doors[slot].hide_actor()
	if faces[slot] != null:
		faces[slot].hide_actor()
	if pictures[slot] != null:
		pictures[slot].hide_actor()
	if labels[slot] != null:
		labels[slot].visible = false

func animate_picture(slot: int) -> void:
	var picture_actor: TlcActor = pictures[slot]
	if picture_actor == null:
		return
	picture_actor.layer = PICTURE_ANIMATING_LAYER
	picture_actor.resume()

func is_picture_playing(slot: int) -> bool:
	var picture_actor: TlcActor = pictures[slot]
	return picture_actor != null and is_instance_valid(picture_actor) and picture_actor.is_active() and picture_actor.state == TlcActor.ActorState.PLAYING

func is_picture_settled(slot: int) -> bool:
	var picture_actor: TlcActor = pictures[slot]
	return picture_actor == null or not is_instance_valid(picture_actor) or not picture_actor.is_active() or picture_actor.state == TlcActor.ActorState.HELD

func _face(slot: int) -> TlcActor:
	if faces[slot] == null:
		faces[slot] = screen.create_placed_actor(Rr1Assets.MATCH_CARD_FACE, FACE_LAYER, Rr1Assets.MATCH_DOOR_POSITIONS[slot] + Rr1Assets.MATCH_CARD_FACE_OFFSET)
	return faces[slot]

func _picture(slot: int, card: MatchCard) -> TlcActor:
	if pictures[slot] == null:
		var picture_actor = screen.create_placed_actor(Rr1Words.picture_sheet(card.record), PICTURE_LAYER, Rr1Assets.MATCH_DOOR_POSITIONS[slot] + Rr1Assets.MATCH_CARD_FACE_OFFSET)
		if picture_actor != null:
			picture_actor.screen_callback.connect(_on_picture_callback.bind(slot))
		pictures[slot] = picture_actor
	return pictures[slot]

func _label(slot: int, card: MatchCard) -> TlcTextLabel:
	if labels[slot] == null:
		var font = screen.stage.pack.font(Rr1Assets.WORD_FONT)
		if font == null:
			push_error("MatchBoard: font " + Rr1Assets.WORD_FONT + " is not in the pack")
			return null
		var center = Rr1Assets.MATCH_DOOR_POSITIONS[slot] + Rr1Assets.MATCH_CARD_TEXT_CENTER_OFFSET
		var text_label = TlcTextLabel.create(font, card.face_text(), Rr1Assets.MATCH_CARD_TEXT_INK, center, TlcTextLabel.Alignment.CENTER)
		_face(slot).add_child(text_label)
		labels[slot] = text_label
	return labels[slot]

func _on_picture_callback(code: int, event: TlcAnimationEvent, slot: int) -> void:
	if Rr1Assets.word_picture_callback_record(code) < 0:
		return
	if rules.level == SINGLE_EFFECT_LEVEL and slot != first_open_slot:
		return
	var channel = screen.sound_channel()
	if channel == null:
		return
	if channel.is_playing():
		channel.stop()
	var record = rules.card_at(slot).record
	if event.offset_x < Rr1Words.picture_effect_count(record):
		channel.play(Rr1Words.picture_effect(record, event.offset_x), PICTURE_EFFECT_PRIORITY, TlcSoundChannel.Category.EFFECT)
