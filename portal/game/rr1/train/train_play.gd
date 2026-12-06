extends RefCounted

const NO_SLOT = -1
const LAST_STEP = 3

var screen = null
var pending_slot = NO_SLOT

func board() -> TrainBoard:
	return screen.board

func rules() -> TrainRules:
	return screen.rules

func pick(slot: int) -> bool:
	var train_rules = rules()
	if train_rules.choices == null or slot < 0 or slot >= train_rules.choices.words.size():
		return true
	var step = train_rules.step
	pending_slot = slot
	if not await screen.wait_silent():
		return false
	board().rabbit_talks()
	if not await screen.rabbit_says(Rr1Assets.spoken_word(train_rules.choices.word_indices[slot])):
		return false
	board().rabbit_done()
	board().picked_word = train_rules.choices.words[slot]
	board().lift(slot, step)
	if not await screen.sequence.until(func(): return board().is_crane_holding(slot, step)):
		return false
	board().drop_on_car(slot, step, step)
	if not await screen.wait_silent():
		return false
	screen.stop_sound()
	if slot == train_rules.choices.winner_index:
		return await _correct(step)
	return await _wrong(step)

func _correct(step: int) -> bool:
	screen.running = "praise"
	board().engine_talks()
	var line_sets: Array = Rr1Assets.TRAIN_PRAISE_LINES[step - 1]
	for key in line_sets[screen.roll(line_sets.size()) - 1]:
		if not await screen.engine_says(key):
			return false
	board().engine_done()
	screen.stop_sound()
	if step == LAST_STEP:
		return await depart(true)
	return await advance()

func _wrong(step: int) -> bool:
	screen.running = "wrong"
	if rules().wrong_streak + 1 < TrainRules.FAIL_STREAK:
		return await _first_wrong(step)
	if not await jolt(step):
		return false
	screen.running = "wrong"
	board().engine_talks()
	var lines = Rr1Assets.TRAIN_SECOND_WRONG_LINES
	if not await screen.engine_says(lines[screen.roll(lines.size()) - 1]):
		return false
	board().engine_done()
	screen.stop_sound()
	return await depart(false)

func _first_wrong(step: int) -> bool:
	if not await screen.wait_silent():
		return false
	board().play_face_reaction()
	board().engine_talks()
	board().engine_line()
	screen.speak(Rr1Assets.TRAIN_FIRST_WRONG_ENGINE_LINE)
	if not await screen.sequence.wait_ticks(Rr1Assets.TRAIN_FACE_REACTION_TICKS):
		return false
	board().face_reaction.hide_actor()
	if not await screen.wait_silent():
		return false
	board().engine_done()
	if not await jolt(step):
		return false
	if not await advance():
		return false
	screen.running = "hint"
	board().rabbit_talks()
	board().set_current_flags(rules().step, TrainRules.shared_letters(rules().current_word(), rules().winner_word()))
	if not await screen.rabbit_says(Rr1Assets.TRAIN_FIRST_WRONG_RABBIT_LINE, true):
		return false
	screen.skip_requested = false
	board().rabbit_done()
	screen.stop_sound()
	board().clear_flags()
	return true

func jolt(step: int) -> bool:
	screen.running = "jolt"
	board().start_jolt()
	if not await screen.sequence.until(func(): return board().is_jolt_done(step) and screen.is_silent()):
		return false
	board().end_jolt()
	return true

func depart(complete: bool) -> bool:
	screen.running = "departure"
	var step = rules().step
	var loaded_cars = TrainBoard.LOADED_CAR_COUNT if complete else step - 1
	board().start_departure(complete, loaded_cars, pending_slot)
	if complete:
		screen.effect(Rr1Assets.TRAIN_COMPLETE_SOUND)
	var departing = func():
		var moving = board().is_departure_running()
		if moving and screen.is_silent():
			screen.effect(Rr1Assets.TRAIN_CHUG_SOUND)
		return not moving and screen.is_silent()
	if not await screen.sequence.until(departing):
		return false
	screen.stop_sound()
	board().end_departure()
	return await advance()

func advance() -> bool:
	screen.stop_sound()
	var new_train = false
	if pending_slot != NO_SLOT:
		var result = rules().pick(pending_slot, screen.stage.random)
		pending_slot = NO_SLOT
		board().picked_word = ""
		new_train = result != null and (result.complete or result.failed)
	if new_train:
		if not screen.start_train():
			return false
		board().hide_car_boxes()
	board().show_step_crates(rules().step)
	if new_train:
		return await screen.run_intro()
	return true
