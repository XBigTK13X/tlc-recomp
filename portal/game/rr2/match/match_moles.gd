class_name Rr2MatchMoles
extends RefCounted

const MOLE_ROW_LAYER = 1
const SPARKLE_ROW_LAYER = 2

var screen: Rr2MatchScreen = null
var actors: Array[TlcActor] = []
var labels: Array[TlcTextLabel] = []
var sparkles: Array[TlcActor] = []
var showing_counts: Array[int] = []

static func create(owner_screen: Rr2MatchScreen) -> Rr2MatchMoles:
	var moles = Rr2MatchMoles.new()
	moles.screen = owner_screen
	moles._build()
	return moles

func deal() -> void:
	var level = screen.rules.level
	var shift = Rr2Assets.MATCH_FIRST_LEVEL_MOLE_SHIFT if level == 0 else Vector2i.ZERO
	for ii in actors.size():
		var card = screen.rules.cards[ii]
		var actor = actors[ii]
		actor.load_sheet(screen.stage.pack.sheet(Rr2Assets.MATCH_MOLES[card.sheet_row][level]))
		actor.set_base_position(Rr2Assets.MATCH_MOLE_ORIGIN + Rr2Assets.match_card_offset(ii) + shift)
		actor.show_still(Rr2Assets.MATCH_MOLE_CLOSED)
		labels[ii].set_ink(Rr2Assets.MATCH_TEXT_INKS[level])
		labels[ii].set_text(card.word)
		labels[ii].visible = false
		showing_counts[ii] = 0
	for sparkle in sparkles:
		sparkle.hide_actor()

func rise(card_index: int) -> void:
	showing_counts[card_index] = 0
	actors[card_index].play(Rr2Assets.MATCH_MOLE_RISE)

func tick() -> bool:
	sync_labels()
	var resolve_due = false
	for card_index in [screen.rules.first_card, screen.rules.second_card]:
		if card_index < 0 or actors[card_index].state != TlcActor.ActorState.HELD:
			continue
		if actors[card_index].track_index == Rr2Assets.MATCH_MOLE_RISE:
			_show(card_index, Rr2Assets.MATCH_MOLE_SHOWING[0])
			screen.say_word(card_index)
		elif card_index == screen.rules.second_card and showing_counts[card_index] >= Rr2MatchRules.SHOWINGS_BEFORE_RESOLVE:
			resolve_due = true
		else:
			_show(card_index, _roll_showing_track())
	return resolve_due

func resolve(audible: bool = true) -> Rr2MatchRules.Outcome:
	var cards_up = [screen.rules.first_card, screen.rules.second_card]
	var outcome = screen.rules.resolve()
	if outcome == Rr2MatchRules.Outcome.NONE:
		return outcome
	var found = outcome == Rr2MatchRules.Outcome.PAIR
	for ii in cards_up.size():
		actors[cards_up[ii]].play(Rr2Assets.MATCH_MOLE_EMPTY if found else Rr2Assets.MATCH_MOLE_SINK)
		if found and audible:
			_sparkle(sparkles[ii], cards_up[ii])
	sync_labels()
	if audible:
		screen.play_effect(Rr2Assets.MATCH_PAIR_EFFECTS[screen.rules.level] if found else Rr2Assets.MATCH_MISS_EFFECT)
	return outcome

func sync_labels() -> void:
	for ii in labels.size():
		var actor = actors[ii]
		var label = labels[ii]
		label.visible = actor.is_active() and Rr2Assets.MATCH_MOLE_SHOWING.has(actor.track_index) and not actor.drawn_cels.is_empty()
		if not label.visible:
			continue
		_attach(label, actor)
		label.place(_text_point(actor))

func release() -> void:
	for label in labels:
		if is_instance_valid(label):
			_attach(label, screen.stage.text_layer)

func _build() -> void:
	for ii in Rr2MatchRules.CARD_COUNT:
		var layer = ii / Rr2MatchRules.COLUMNS + MOLE_ROW_LAYER
		actors.append(screen.create_actor(Rr2Assets.MATCH_MOLES[0][0], layer))
		var label = screen.create_text_label(Rr2Assets.MATCH_FONT, "", Rr2Assets.MATCH_TEXT_INKS[0], Vector2i.ZERO, TlcTextLabel.Alignment.CENTER)
		label.visible = false
		labels.append(label)
		showing_counts.append(0)
	for ii in Rr2Assets.MATCH_SPARKLE_COUNT:
		sparkles.append(screen.create_actor(Rr2Assets.MATCH_SPARKLE, SPARKLE_ROW_LAYER))

func _show(card_index: int, track: int) -> void:
	showing_counts[card_index] += 1
	actors[card_index].play(track)

func _roll_showing_track() -> int:
	var roll = screen.stage.random.randi() % Rr2Assets.MATCH_MOLE_SHOWING_ROLL
	return Rr2Assets.MATCH_MOLE_SHOWING[roll if roll < Rr2Assets.MATCH_MOLE_SHOWING.size() else 0]

func _sparkle(sparkle: TlcActor, card_index: int) -> void:
	var row_shift = Rr2Assets.MATCH_FIRST_SHEET_ROW_SHIFT if screen.rules.cards[card_index].sheet_row == 0 else Vector2i.ZERO
	sparkle.layer = card_index / Rr2MatchRules.COLUMNS + SPARKLE_ROW_LAYER
	sparkle.set_base_position(Rr2Assets.MATCH_SPARKLE_ORIGIN + Rr2Assets.match_card_offset(card_index) + Rr2Assets.MATCH_LEVEL_OFFSETS[screen.rules.level] + row_shift)
	sparkle.play(Rr2Assets.SheetTrack.FIRST)

func _text_point(actor: TlcActor) -> Vector2i:
	var drawn: Dictionary = actor.drawn_cels[0]
	if screen.rules.level == 0:
		return drawn.position + Rr2Assets.MATCH_FIRST_LEVEL_TEXT_OFFSET
	return drawn.position + Vector2i(actor.sheet.cel_size(drawn.cel).x / 2, Rr2Assets.MATCH_TEXT_DROP)

func _attach(label: TlcTextLabel, parent: Node) -> void:
	if label.get_parent() == parent:
		return
	if label.get_parent() != null:
		label.get_parent().remove_child(label)
	parent.add_child(label)
