class_name TrainBoard
extends RefCounted

const FIRST_TRACK = Rr1Assets.SheetTrack.FIRST
const SLOT_COUNT = 3
const STEP_COUNT = 3
const LOADED_CAR_COUNT = 3
const CRATE_TEXT_OFFSET = Vector2i(0, -4)
const CRATE_LETTER_OFFSET = Vector2i(0, 10)
const CARD_TEXT_OFFSET = Vector2i(2, -5)
const CARD_LETTER_OFFSET = Vector2i(2, 9)
const OUTLINE_INSETS = [1, 2, 3]

var screen: Rr1Screen = null
var on_callback = Callable()
var mat: TlcActor = null
var engine_face: TlcActor = null
var face_reaction: TlcActor = null
var rabbit_head: TlcActor = null
var idle_crane: TlcActor = null
var static_train: TlcActor = null
var card: TlcActor = null
var marker: TlcActor = null
var crates: Array = []
var cranes: Array = []
var car_boxes: Array[TlcActor] = []
var jolt: TlcActor = null
var card_jolt: TlcActor = null
var bounces: Array[TlcActor] = []
var settles: Array[TlcActor] = []
var bounce_cels: Array[int] = [0, 0, 0]
var departure_whole: TlcActor = null
var departure_card: TlcActor = null
var departure_cars: Array[TlcActor] = []
var blank_crates: Array[TlcActor] = []
var departure_cels = 0
var departure_thresholds: Array = []
var picked_word = ""
var crate_flags: Array = [[], [], []]
var card_flags: Array = []
var car_flags: Array = [[], [], []]
var crate_texts: Array[TrainWordText] = []
var card_text: TrainWordText = null
var car_texts: Array[TrainWordText] = []
var bounce_texts: Array[TrainWordText] = []
var settle_texts: Array[TrainWordText] = []
var departure_card_text: TrainWordText = null
var departure_car_texts: Array[TrainWordText] = []
var outlines: Array = []

static func create(board_screen: Rr1Screen, callback: Callable) -> TrainBoard:
	var board = TrainBoard.new()
	board.screen = board_screen
	board.on_callback = callback
	board._build()
	return board

static func cel_center(actor: TlcActor) -> Vector2i:
	var drawn: Dictionary = actor.drawn_cels[0]
	return drawn["position"] + actor.sheet.cel_size(drawn["cel"]) / 2

static func cel_rect(actor: TlcActor) -> Rect2i:
	var drawn: Dictionary = actor.drawn_cels[0]
	return Rect2i(drawn["position"], actor.sheet.cel_size(drawn["cel"]))

func _build() -> void:
	mat = _still(Rr1Assets.TRAIN_MAT, Rr1Assets.TRAIN_LAYER_MAT, Rr1Assets.TRAIN_MAT_POSITION)
	engine_face = _hidden(Rr1Assets.TRAIN_ENGINE_TALKING_FACE, Rr1Assets.TRAIN_LAYER_ENGINE_FACE, Rr1Assets.TRAIN_ENGINE_FACE_POSITION)
	engine_face.reset_when_sound_idle = true
	face_reaction = _hidden(Rr1Assets.TRAIN_ENGINE_FACE_IDLE, Rr1Assets.TRAIN_LAYER_FACE_REACTION, Rr1Assets.TRAIN_ENGINE_FACE_POSITION)
	rabbit_head = _hidden(Rr1Assets.TRAIN_RABBIT_TALKING_HEAD, Rr1Assets.TRAIN_LAYER_RABBIT_HEAD, Rr1Assets.TRAIN_RABBIT_HEAD_POSITION)
	rabbit_head.reset_when_sound_idle = true
	idle_crane = _still(Rr1Assets.TRAIN_CRANE_IDLE, Rr1Assets.TRAIN_LAYER_CRANE_IDLE, Rr1Assets.TRAIN_CRANE_POSITION)
	static_train = _still(Rr1Assets.TRAIN_ENGINE_AND_CARS, Rr1Assets.TRAIN_LAYER_STATIC_TRAIN, Rr1Assets.TRAIN_WHOLE_TRAIN_POSITION)
	card = _still(Rr1Assets.TRAIN_WORD_CARD, Rr1Assets.TRAIN_LAYER_CARD, Rr1Assets.TRAIN_WORD_CARD_POSITION)
	marker = _hidden(Rr1Assets.TRAIN_ENGINE_CARD_MARKER, Rr1Assets.TRAIN_LAYER_MARKER, Rr1Assets.TRAIN_ENGINE_CARD_MARKER_POSITION)
	for slot in SLOT_COUNT:
		var slot_crates: Array[TlcActor] = []
		var slot_cranes: Array[TlcActor] = []
		for step_index in STEP_COUNT:
			slot_crates.append(_hidden(Rr1Assets.TRAIN_BOX_DROP[slot][step_index], Rr1Assets.TRAIN_LAYER_CRATE, Rr1Assets.TRAIN_CRATE_POSITIONS[slot]))
			slot_cranes.append(_hidden(Rr1Assets.TRAIN_CRANE_CARRY[slot][step_index], Rr1Assets.TRAIN_LAYER_CRANE, Rr1Assets.TRAIN_CRANE_POSITION))
		crates.append(slot_crates)
		cranes.append(slot_cranes)
	for ii in LOADED_CAR_COUNT:
		var car_position: Vector2i = Rr1Assets.TRAIN_CAR_POSITIONS[ii]
		car_boxes.append(_hidden(Rr1Assets.TRAIN_CAR_BOX, Rr1Assets.TRAIN_LAYER_CAR, car_position))
		bounces.append(_hidden(Rr1Assets.TRAIN_CAR_BOX_BOUNCE, Rr1Assets.TRAIN_LAYER_BOUNCE, car_position))
		settles.append(_hidden(Rr1Assets.TRAIN_CAR_BOX_SETTLE, Rr1Assets.TRAIN_LAYER_BOUNCE, car_position))
		bounces[ii].cel_drawing.connect(_count_bounce_cel.bind(ii))
	jolt = _hidden(Rr1Assets.TRAIN_JOLT, Rr1Assets.TRAIN_LAYER_CAR, Rr1Assets.TRAIN_WHOLE_TRAIN_POSITION)
	card_jolt = _hidden(Rr1Assets.TRAIN_CARD_JOLT, Rr1Assets.TRAIN_LAYER_CARD, Rr1Assets.TRAIN_WORD_CARD_POSITION)
	var callback_actors: Array = [jolt] + bounces + settles
	for slot in SLOT_COUNT:
		callback_actors += crates[slot] + cranes[slot]
	for actor in callback_actors:
		actor.screen_callback.connect(on_callback)
	for ii in SLOT_COUNT:
		crate_texts.append(_word_text())
	card_text = _word_text()
	for ii in LOADED_CAR_COUNT:
		car_texts.append(_word_text())
		bounce_texts.append(_word_text())
		settle_texts.append(_word_text())
		departure_car_texts.append(_word_text())
		var car_outline: Array[TlcInkRect] = []
		for inset in OUTLINE_INSETS:
			var shape = TlcInkRect.create(Rect2i(0, 0, 1, 1), Rr1Assets.TRAIN_OUTLINE_INK, false)
			shape.visible = false
			screen.stage.text_layer.add_child(shape)
			car_outline.append(shape)
		outlines.append(car_outline)
	departure_card_text = _word_text()

func _hidden(sheet_key: String, layer: int, base_position: Vector2i) -> TlcActor:
	return screen.create_placed_actor(sheet_key, layer, base_position)

func _still(sheet_key: String, layer: int, base_position: Vector2i) -> TlcActor:
	var actor = _hidden(sheet_key, layer, base_position)
	actor.show_still(FIRST_TRACK)
	return actor

func _label(alignment: TlcTextLabel.Alignment) -> TlcTextLabel:
	var label = screen.create_text_label(Rr1Assets.WORD_FONT, "", Rr1Assets.TRAIN_WORD_INK, Vector2i.ZERO, alignment)
	label.visible = false
	return label

func _word_text() -> TrainWordText:
	var word_text = TrainWordText.new()
	word_text.home = screen.stage.text_layer
	word_text.label = _label(TlcTextLabel.Alignment.CENTER)
	for ii in TrainRules.WORD_LENGTH:
		word_text.letters.append(_label(TlcTextLabel.Alignment.LEFT))
	return word_text

func _word_texts() -> Array[TrainWordText]:
	var result: Array[TrainWordText] = []
	result.append_array(crate_texts)
	result.append(card_text)
	result.append_array(car_texts)
	result.append_array(bounce_texts)
	result.append_array(settle_texts)
	result.append(departure_card_text)
	result.append_array(departure_car_texts)
	return result

func release() -> void:
	for word_text in _word_texts():
		word_text.detach()
	for car_outline in outlines:
		for shape in car_outline:
			if is_instance_valid(shape):
				shape.get_parent().remove_child(shape)
				shape.free()
	outlines.clear()
	release_departure()

func set_layer(actor: TlcActor, layer: int) -> void:
	actor.layer = screen.layer_base + layer
	screen.stage.change_actor_layer(actor)

func show_at(actor: TlcActor, layer: int) -> void:
	set_layer(actor, layer)
	actor.show_still(FIRST_TRACK)

func rabbit_talks() -> void:
	show_at(rabbit_head, Rr1Assets.TRAIN_LAYER_RABBIT_HEAD)

func rabbit_line() -> void:
	if not rabbit_head.is_active():
		rabbit_talks()
	rabbit_head.resume()

func rabbit_reset() -> void:
	if rabbit_head.is_active():
		rabbit_head.reset()

func rabbit_done() -> void:
	rabbit_head.hide_actor()

func engine_talks() -> void:
	show_at(engine_face, Rr1Assets.TRAIN_LAYER_ENGINE_FACE)

func engine_line() -> void:
	if not engine_face.is_active():
		engine_talks()
	engine_face.resume()

func engine_done() -> void:
	engine_face.hide_actor()

func play_face_reaction() -> void:
	set_layer(face_reaction, Rr1Assets.TRAIN_LAYER_FACE_REACTION)
	face_reaction.play(FIRST_TRACK)

func crate(slot: int, step: int) -> TlcActor:
	return crates[slot][step - 1]

func crane(slot: int, step: int) -> TlcActor:
	return cranes[slot][step - 1]

func hide_crates_and_cranes() -> void:
	for slot in SLOT_COUNT:
		for step_index in STEP_COUNT:
			crates[slot][step_index].hide_actor()
			cranes[slot][step_index].hide_actor()

func show_step_crates(step: int) -> void:
	hide_crates_and_cranes()
	show_at(idle_crane, Rr1Assets.TRAIN_LAYER_CRANE_IDLE)
	if step < 1 or step > STEP_COUNT:
		return
	for slot in SLOT_COUNT:
		show_at(crate(slot, step), Rr1Assets.TRAIN_LAYER_CRATE)

func shown_crates() -> Array[TlcActor]:
	var shown: Array[TlcActor] = []
	for slot in SLOT_COUNT:
		for actor in crates[slot]:
			if actor.is_active():
				shown.append(actor)
	return shown

func lift(slot: int, step: int) -> void:
	idle_crane.hide_actor()
	var lifted = crate(slot, step)
	set_layer(lifted, Rr1Assets.TRAIN_LAYER_CRATE_LIFTED)
	lifted.resume()
	var carrier = crane(slot, step)
	set_layer(carrier, Rr1Assets.TRAIN_LAYER_CRANE)
	carrier.play(FIRST_TRACK)

func is_crane_holding(slot: int, step: int) -> bool:
	var carrier = crane(slot, step)
	return carrier.state == TlcActor.ActorState.HELD or not carrier.is_active()

func drop_on_car(slot: int, step: int, car: int) -> void:
	crate(slot, step).hide_actor()
	crane(slot, step).hide_actor()
	show_at(idle_crane, Rr1Assets.TRAIN_LAYER_CRANE_IDLE)
	show_at(car_boxes[car - 1], Rr1Assets.TRAIN_LAYER_CAR)

func hide_car_boxes() -> void:
	for car_box in car_boxes:
		car_box.hide_actor()

func set_current_flags(step: int, flags: Array) -> void:
	if step <= 1:
		card_flags = flags
	else:
		car_flags[step - 2] = flags

func clear_flags() -> void:
	crate_flags = [[], [], []]
	card_flags = []
	car_flags = [[], [], []]

func start_jolt() -> void:
	static_train.hide_actor()
	card.hide_actor()
	marker.hide_actor()
	set_layer(jolt, Rr1Assets.TRAIN_LAYER_CAR)
	jolt.play(FIRST_TRACK)
	set_layer(card_jolt, Rr1Assets.TRAIN_LAYER_CARD)
	card_jolt.play(FIRST_TRACK)

func jolt_car(car: int, step: int) -> void:
	if car < 1 or car > LOADED_CAR_COUNT:
		return
	car_boxes[car - 1].hide_actor()
	if car == step:
		bounce_cels[car - 1] = 0
		set_layer(bounces[car - 1], Rr1Assets.TRAIN_LAYER_BOUNCE)
		bounces[car - 1].play(FIRST_TRACK)
	elif car < step:
		set_layer(settles[car - 1], Rr1Assets.TRAIN_LAYER_BOUNCE)
		settles[car - 1].play(FIRST_TRACK)

func is_jolt_done(step: int) -> bool:
	var jolt_held = jolt.state == TlcActor.ActorState.HELD or not jolt.is_active()
	var bounce_done = step > LOADED_CAR_COUNT or not bounces[step - 1].is_active()
	return jolt_held and bounce_done

func end_jolt() -> void:
	jolt.hide_actor()
	card_jolt.hide_actor()
	show_at(static_train, Rr1Assets.TRAIN_LAYER_STATIC_TRAIN)
	show_at(card, Rr1Assets.TRAIN_LAYER_CARD_RESHOWN)

func _tick_settles() -> void:
	for ii in LOADED_CAR_COUNT:
		if settles[ii].is_active() and settles[ii].state == TlcActor.ActorState.HELD:
			settles[ii].hide_actor()
			show_at(car_boxes[ii], Rr1Assets.TRAIN_LAYER_CAR)

func _count_bounce_cel(_event_index: int, car_index: int) -> void:
	bounce_cels[car_index] += 1

func _count_departure_cel(_event_index: int) -> void:
	departure_cels += 1

func start_departure(complete: bool, loaded_cars: int, picked_slot: int) -> void:
	release_departure()
	static_train.hide_actor()
	card.hide_actor()
	marker.hide_actor()
	hide_car_boxes()
	hide_crates_and_cranes()
	for slot in SLOT_COUNT:
		if slot != picked_slot:
			blank_crates.append(_still(Rr1Assets.TRAIN_BLANK_CRATES[slot], Rr1Assets.TRAIN_LAYER_CRATE, Rr1Assets.TRAIN_BLANK_CRATE_POSITIONS[slot]))
	departure_cels = 0
	departure_thresholds = Rr1Assets.TRAIN_DEPART_COMPLETE_TEXT_CELS if complete else Rr1Assets.TRAIN_DEPART_FAILED_TEXT_CELS
	var whole_key = Rr1Assets.TRAIN_DEPART_COMPLETE if complete else Rr1Assets.TRAIN_DEPART_FAILED
	var card_key = Rr1Assets.TRAIN_DEPART_COMPLETE_CARD if complete else Rr1Assets.TRAIN_DEPART_FAILED_CARD
	var car_keys: Array = Rr1Assets.TRAIN_DEPART_COMPLETE_CARS if complete else Rr1Assets.TRAIN_DEPART_FAILED_CARS
	departure_whole = _hidden(whole_key, Rr1Assets.TRAIN_LAYER_DEPARTURE, Rr1Assets.TRAIN_WHOLE_TRAIN_POSITION)
	departure_whole.cel_drawing.connect(_count_departure_cel)
	departure_whole.screen_callback.connect(on_callback)
	departure_whole.play(FIRST_TRACK)
	departure_card = _hidden(card_key, Rr1Assets.TRAIN_LAYER_CARD, Rr1Assets.TRAIN_WORD_CARD_POSITION)
	departure_card.play(FIRST_TRACK)
	for ii in mini(loaded_cars, LOADED_CAR_COUNT):
		var car_actor = _hidden(car_keys[ii], Rr1Assets.TRAIN_LAYER_CAR, Rr1Assets.TRAIN_CAR_POSITIONS[ii])
		car_actor.play(FIRST_TRACK)
		departure_cars.append(car_actor)

func is_departure_running() -> bool:
	return departure_whole != null and departure_whole.is_active() and departure_whole.state != TlcActor.ActorState.HELD

func release_departure() -> void:
	var departing: Array[TlcActor] = []
	departing.append_array(blank_crates)
	departing.append_array(departure_cars)
	if departure_whole != null:
		departing.append(departure_whole)
	if departure_card != null:
		departing.append(departure_card)
	departure_card_text.detach()
	for word_text in departure_car_texts:
		word_text.detach()
	for actor in departing:
		screen.release_actor(actor)
	blank_crates.clear()
	departure_cars.clear()
	departure_whole = null
	departure_card = null

func end_departure() -> void:
	release_departure()
	show_at(static_train, Rr1Assets.TRAIN_LAYER_STATIC_TRAIN)
	show_at(card, Rr1Assets.TRAIN_LAYER_CARD_RESHOWN)

func car_word(rules: TrainRules, car: int) -> String:
	if car < rules.cars.size() and rules.cars[car] != "":
		return rules.cars[car]
	return picked_word if car == rules.step else ""

func sync(rules: TrainRules) -> void:
	_tick_settles()
	var choice_words: Array[String] = rules.choices.words if rules.choices != null else []
	for slot in SLOT_COUNT:
		var carrier: TlcActor = null
		for actor in crates[slot]:
			if actor.is_active():
				carrier = actor
		var choice_word = choice_words[slot] if slot < choice_words.size() else ""
		crate_texts[slot].show_on(carrier, choice_word, CRATE_TEXT_OFFSET, CRATE_LETTER_OFFSET, crate_flags[slot])
	var engine_word = rules.cars[0] if not rules.cars.is_empty() else ""
	var card_carrier = card if card.is_active() else card_jolt
	card_text.show_on(card_carrier, engine_word, CARD_TEXT_OFFSET, CARD_LETTER_OFFSET, card_flags)
	_sync_marker(rules.step)
	for ii in LOADED_CAR_COUNT:
		var word = car_word(rules, ii + 1)
		car_texts[ii].show_on(car_boxes[ii], word, CRATE_TEXT_OFFSET, CRATE_LETTER_OFFSET, car_flags[ii])
		_sync_outline(ii, rules.step == ii + 2)
		var bounce_word = picked_word if bounce_cels[ii] <= Rr1Assets.TRAIN_BOUNCE_TEXT_CELS else ""
		bounce_texts[ii].show_on(bounces[ii], bounce_word, CRATE_TEXT_OFFSET, CRATE_LETTER_OFFSET, [])
		settle_texts[ii].show_on(settles[ii], word, CRATE_TEXT_OFFSET, CRATE_LETTER_OFFSET, [])
	_sync_departure(rules, engine_word)

func _sync_marker(step: int) -> void:
	var wanted = card.is_active() and step == 1
	if wanted and not marker.is_active():
		show_at(marker, Rr1Assets.TRAIN_LAYER_MARKER)
	elif not wanted and marker.is_active():
		marker.hide_actor()

func _sync_outline(car_index: int, holds_current_word: bool) -> void:
	var car_box = car_boxes[car_index]
	var shown = holds_current_word and car_box.is_active() and not car_box.drawn_cels.is_empty()
	var box_rect = cel_rect(car_box) if shown else Rect2i()
	for ii in OUTLINE_INSETS.size():
		var shape: TlcInkRect = outlines[car_index][ii]
		shape.visible = shown
		if not shown:
			continue
		TrainWordText.attach(shape, car_box)
		var inset: int = OUTLINE_INSETS[ii]
		var inset_rect = box_rect.grow(-inset)
		if shape.rect != inset_rect:
			shape.place(inset_rect)

func _sync_departure(rules: TrainRules, engine_word: String) -> void:
	if departure_whole == null:
		return
	var card_word = engine_word if departure_cels < departure_thresholds[0] else ""
	departure_card_text.show_on(departure_card, card_word, CARD_TEXT_OFFSET, CARD_LETTER_OFFSET, [])
	for ii in departure_car_texts.size():
		var car_actor = departure_cars[ii] if ii < departure_cars.size() else null
		var word = car_word(rules, ii + 1) if departure_cels < departure_thresholds[ii + 1] else ""
		departure_car_texts[ii].show_on(car_actor, word, CRATE_TEXT_OFFSET, CRATE_LETTER_OFFSET, [])

func outline_shown(car: int) -> bool:
	return car >= 1 and car <= outlines.size() and outlines[car - 1][0].visible
