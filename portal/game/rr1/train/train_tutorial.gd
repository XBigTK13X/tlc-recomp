extends RefCounted

const FIRST_TRACK = Rr1Assets.SheetTrack.FIRST
const STAGE_COUNT = 3
const TUTORIAL_STEP = 1
const LOADED_STEP = 2
const FIRST_CAR = 1
const SLOT_FIRST = 0
const HEAD_RIGHT_X = 239
const HEAD_FAR_RIGHT_X = 339
const HEAD_MIDDLE_X = 327
const FIRST_LETTER_FLAGS = [true, false, false]
const LAST_TWO_FLAGS = [false, true, true]

var screen = null
var walk: TlcActor = null
var head: TlcActor = null
var button: TlcActor = null
var lines: Array = []

func board() -> TrainBoard:
	return screen.board

func run() -> bool:
	var stages: Array = screen.module.train_tutorial_data()
	if stages.size() < STAGE_COUNT:
		push_error("TrainTutorial: the pack has no train_tutorial table")
		return true
	screen.running = "tutorial"
	screen.tutorial_running = true
	screen.skip_requested = false
	screen.pending_choice = ""
	lines = Rr1Assets.train_demo_lines()
	screen.set_base_spots(false)
	screen.hotspots.add_rect(screen.PLAY_GAME_SPOT, Rr1Assets.TRAIN_PLAY_GAME_RECT)
	button = screen.create_placed_actor(Rr1Assets.DEMO_PLAY_GAME_BUTTON, Rr1Assets.TRAIN_LAYER_PLAY_GAME, Rr1Assets.DEMO_PLAY_GAME_BUTTON_ACTIVITY_POSITION)
	button.play(FIRST_TRACK)
	board().hide_car_boxes()
	screen.rules.load_stage(stages[0], TUTORIAL_STEP, Rr1Assets.TRAIN_TUTORIAL_WINNER_SLOT)
	board().show_step_crates(TUTORIAL_STEP)
	board().rabbit_talks()
	board().engine_talks()
	await _script(stages)
	if screen.sequence.is_cancelled():
		return false
	return await _finish()

func _line(demo_offset: int) -> String:
	return lines[demo_offset]

func _go(said: bool) -> bool:
	return said and not screen.skip_requested

func _until(condition: Callable) -> bool:
	return _go(await screen.sequence.until(func(): return screen.skip_requested or condition.call()))

func _held() -> bool:
	return await _until(func(): return walk.state == TlcActor.ActorState.HELD)

func _rabbit(key: String) -> bool:
	return _go(await screen.rabbit_says(key, true))

func _engine(key: String) -> bool:
	return _go(await screen.engine_says(key, true))

func _mat_talks(head_x: int) -> void:
	head.set_base_position(Vector2i(head_x, Rr1Assets.TRAIN_MAT_HEAD_POSITION.y))
	board().show_at(head, Rr1Assets.TRAIN_LAYER_MAT_HEAD)
	if walk.state == TlcActor.ActorState.HELD:
		walk.resume()

func _mat_start(key: String) -> void:
	if not head.is_active():
		board().show_at(head, Rr1Assets.TRAIN_LAYER_MAT_HEAD)
	head.resume()
	screen.speak(key)

func _mat(demo_offset: int) -> bool:
	_mat_start(_line(demo_offset))
	return _go(await screen.wait_silent(true))

func _mat_says(demo_offset: int, head_x: int) -> bool:
	_mat_talks(head_x)
	return await _mat(demo_offset)

func _mat_stops() -> void:
	head.hide_actor()
	if walk.state == TlcActor.ActorState.HELD:
		walk.resume()

func _head_reset() -> void:
	if head.is_active():
		head.reset()

func _script(stages: Array) -> bool:
	for key in Rr1Assets.TRAIN_FIRST_VISIT_RABBIT_LINES:
		if not await _rabbit(key):
			return false
	board().rabbit_reset()
	for key in Rr1Assets.TRAIN_FIRST_VISIT_ENGINE_LINES:
		if not await _engine(key):
			return false
	if not await _until(screen.is_silent):
		return false
	screen.stop_sound()
	board().rabbit_done()
	board().engine_done()
	board().mat.hide_actor()
	walk = screen.create_placed_actor(Rr1Assets.TRAIN_MAT_DEMO_WALK, Rr1Assets.TRAIN_LAYER_MAT_WALK, Rr1Assets.TRAIN_MAT_WALK_POSITION)
	walk.play(FIRST_TRACK)
	head = screen.create_placed_actor(Rr1Assets.TRAIN_MAT_TALKING_HEAD, Rr1Assets.TRAIN_LAYER_MAT_HEAD, Rr1Assets.TRAIN_MAT_HEAD_POSITION)
	head.reset_when_sound_idle = true
	screen.rules.load_stage(stages[1], TUTORIAL_STEP, Rr1Assets.TRAIN_TUTORIAL_WINNER_SLOT)
	return await _walkthrough(stages) and await _loaded_car()

func _walkthrough(stages: Array) -> bool:
	var head_x = Rr1Assets.TRAIN_TUTORIAL_HEAD_X
	if not (await _held() and await _mat_says(0, head_x)):
		return false
	_mat_stops()
	if not (await _held() and await _mat_says(1, HEAD_RIGHT_X)):
		return false
	_mat_stops()
	if not (await _held() and await _rabbit(_line(2))):
		return false
	board().rabbit_reset()
	if not await _mat_says(3, head_x):
		return false
	_mat_stops()
	if not await _held():
		return false
	_mat_talks(HEAD_RIGHT_X)
	_mat_start(_line(4))
	board().crate_flags[SLOT_FIRST] = FIRST_LETTER_FLAGS
	if not (await _until(screen.is_silent) and _go(await screen.sequence.wait_ticks(Rr1Assets.TRAIN_TUTORIAL_PAUSE_TICKS))):
		return false
	board().card_flags = FIRST_LETTER_FLAGS
	if not await _mat(5):
		return false
	board().clear_flags()
	if not (await _mat(6) and await _mat(7)):
		return false
	_mat_stops()
	if not (await _held() and await _mat_says(8, head_x)):
		return false
	_head_reset()
	if not await _rabbit(_line(9)):
		return false
	board().rabbit_reset()
	if not await _mat(10):
		return false
	_mat_stops()
	if not (await _held() and await _mat_says(11, HEAD_FAR_RIGHT_X)):
		return false
	board().crate_flags[Rr1Assets.TRAIN_TUTORIAL_WINNER_SLOT] = LAST_TWO_FLAGS
	board().card_flags = LAST_TWO_FLAGS
	if not (await _mat(12) and await _mat(13)):
		return false
	_head_reset()
	if not await _rabbit(_line(14)):
		return false
	board().rabbit_reset()
	_mat_stops()
	if not await _held():
		return false
	board().clear_flags()
	if not await _mat_says(15, HEAD_MIDDLE_X):
		return false
	_head_reset()
	var slot = Rr1Assets.TRAIN_TUTORIAL_WINNER_SLOT
	board().lift(slot, TUTORIAL_STEP)
	board().rabbit_done()
	if not await _until(func(): return board().is_crane_holding(slot, TUTORIAL_STEP) and screen.is_silent()):
		return false
	screen.rules.load_stage(stages[2], LOADED_STEP, slot)
	board().drop_on_car(slot, TUTORIAL_STEP, FIRST_CAR)
	board().rabbit_talks()
	return await _rabbit(_line(16))

func _loaded_car() -> bool:
	board().rabbit_reset()
	board().show_at(board().crate(Rr1Assets.TRAIN_TUTORIAL_WINNER_SLOT, TUTORIAL_STEP), Rr1Assets.TRAIN_LAYER_CRATE_LIFTED)
	_mat_stops()
	if not (await _held() and await _mat_says(17, head.base_position.x)):
		return false
	_head_reset()
	if not (await _rabbit(_line(18)) and await _rabbit(_line(19))):
		return false
	_release_mat()
	for demo_offset in [20, 21, 22]:
		if not await _rabbit(_line(demo_offset)):
			return false
	return true

func _release_mat() -> void:
	for actor in [walk, head]:
		if actor != null:
			screen.release_actor(actor)
	walk = null
	head = null
	board().show_at(board().mat, Rr1Assets.TRAIN_LAYER_MAT)

func _finish() -> bool:
	button.resume()
	screen.rules.step = TUTORIAL_STEP
	var slot = Rr1Assets.TRAIN_TUTORIAL_WINNER_SLOT
	board().show_at(board().crate(slot, TUTORIAL_STEP), Rr1Assets.TRAIN_LAYER_CRATE)
	if board().crane(slot, TUTORIAL_STEP).is_active():
		board().crane(slot, TUTORIAL_STEP).hide_actor()
		board().show_at(board().idle_crane, Rr1Assets.TRAIN_LAYER_CRANE_IDLE)
	var pressed = button
	if not await screen.sequence.until(func(): return not pressed.is_active() or pressed.state == TlcActor.ActorState.HELD):
		return false
	board().rabbit_done()
	board().engine_done()
	screen.stop_sound()
	screen.hotspots.remove(screen.PLAY_GAME_SPOT)
	screen.set_base_spots(true)
	_release_mat()
	screen.release_actor(button)
	button = null
	board().clear_flags()
	board().car_boxes[FIRST_CAR - 1].hide_actor()
	screen.module.session.set_train_tutorial_pending(false)
	screen.module.session.save()
	screen.tutorial_running = false
	screen.skip_requested = false
	if not screen.start_train():
		return false
	if not await screen.play.advance():
		return false
	return await screen.run_engine_word()
