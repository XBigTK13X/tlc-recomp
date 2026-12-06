extends RefCounted

const CELEBRATION_A_COPIES = 5
const CELEBRATION_A = 1
const CELEBRATION_B = 2
const CELEBRATION_C = 3
const CELEBRATION_LAYER = 13
const CELEBRATION_A_LAYER = 10
const FIRST_TRACK = Rr1Assets.SheetTrack.FIRST

var screen = null
var celebration_actors: Array[TlcActor] = []

func board() -> SortBoard:
	return screen.board

func run_go() -> void:
	screen.phase = screen.Phase.GO
	var token = screen.generation
	board().rabbit_talks()
	board().show_sign()
	board().go_lit()
	var rules: SortRules = screen.rules
	if not await screen.say(Rr1Assets.SORT_RULE_LINES_A[Rr1Assets.SORT_RULE_LINE_FOR_SLOT[rules.pattern_slot]], board().head, false):
		return
	board().head_still()
	if not await screen.say(Rr1Assets.sort_letter_sound(rules.pattern_letter), board().head, false) or not screen.is_current(token):
		return
	board().rabbit_stops_talking()
	screen.phase = screen.Phase.IDLE
	await pull_lever()

func pull_lever() -> void:
	var token = screen.generation
	screen.lever_running = true
	var lever = board().lever
	if not await screen.sequence.until_held(lever) or not screen.is_current(token):
		return
	lever.resume()
	board().gears.play(FIRST_TRACK)
	screen.effect(Rr1Assets.SORT_MACHINE_SOUND)
	var released = func(): return not screen.is_current(token) or (lever.state == TlcActor.ActorState.HELD and screen.crate_state != screen.CrateState.IDLE)
	if not await screen.sequence.until(released) or not screen.is_current(token):
		return
	board().gears.show_still(FIRST_TRACK)
	if screen.phase != screen.Phase.TUTORIAL:
		board().rabbit_talks()
		await screen.say(Rr1Assets.spoken_word(screen.rules.current_word_index), board().head, false)
		if not screen.is_current(token):
			return
		board().rabbit_stops_talking()
	screen.lever_running = false

func crate_arrives() -> void:
	if not screen.lever_running or screen.crate_state != screen.CrateState.IDLE:
		return
	start_arriving()

func start_arriving() -> void:
	screen.crate_state = screen.CrateState.ARRIVING
	board().arriving.play(FIRST_TRACK)
	screen.effect(Rr1Assets.SORT_ARRIVE_SOUND)
	screen.timer_armed = screen.phase != screen.Phase.TUTORIAL
	screen.timer_ticks = 0

func play_decision(kept: bool) -> void:
	screen.phase = screen.Phase.DECIDING
	var token = screen.generation
	if not await decide_crate(kept) or not screen.is_current(token):
		return
	screen.crate_state = screen.CrateState.IDLE
	if not screen.rules.is_round_complete():
		screen.phase = screen.Phase.IDLE
		await pull_lever()
		return
	await run_round_end()

func decide_crate(kept: bool) -> bool:
	screen.timer_armed = false
	screen.pending_decision = screen.Decision.NONE
	var token = screen.generation
	if kept:
		return await _keep(token)
	return await _trash(token)

func _keep(token: int) -> bool:
	screen.crate_state = screen.CrateState.KEEPING
	board().pushed_word = screen.rules.current_word()
	screen.effect(Rr1Assets.SORT_PUSH_SOUND)
	board().arriving.hide_actor()
	board().pointer.play(FIRST_TRACK)
	board().pushed.play(FIRST_TRACK)
	if not await screen.sequence.until_finished(board().pointer) or not screen.is_current(token):
		return false
	board().pointer.hide_actor()
	var outcome = _record(true)
	screen.effect(Rr1Assets.SORT_KEEP_CORRECT_SOUND if outcome == SortRules.SortOutcome.CORRECT else Rr1Assets.SORT_KEEP_WRONG_SOUND)
	if not await screen.sequence.until(screen.is_silent) or not screen.is_current(token):
		return false
	board().pushed.hide_actor()
	var rules: SortRules = screen.rules
	var kept_count = rules.kept.size()
	var new_box: TlcActor = board().keep_boxes[kept_count - 1]
	if kept_count >= SortBoard.KEEP_BOX_COUNT or rules.is_round_complete():
		new_box.show_still(Rr1Assets.SORT_NEW_KEEP_BOX_TRACK)
		return true
	screen.effect(Rr1Assets.SORT_CONVEYOR_SOUND)
	board().conveyor.play(Rr1Assets.SORT_CONVEYOR_SHIFT_TRACK)
	for ii in kept_count - 1:
		var older: TlcActor = board().keep_boxes[ii]
		older.play(older.track_index + 1)
	new_box.play(Rr1Assets.SORT_NEW_KEEP_BOX_TRACK)
	return await screen.sequence.until_held(new_box) and screen.is_current(token)

func _trash(token: int) -> bool:
	screen.crate_state = screen.CrateState.TRASHING
	if not await screen.sequence.until(screen.is_silent) or not screen.is_current(token):
		return false
	screen.effect(Rr1Assets.SORT_DROP_SOUND)
	board().chute.resume()
	board().arriving.hide_actor()
	board().dropping.play(FIRST_TRACK)
	var dropped = func(): return not board().dropping.is_active() and screen.is_silent()
	if not await screen.sequence.until(dropped) or not screen.is_current(token):
		return false
	screen.stop_sound()
	board().chute.resume()
	_record(false)
	return true

func _record(kept: bool) -> SortRules.SortOutcome:
	screen.last_decision_kept = kept
	screen.decision_count += 1
	var outcome = screen.rules.decide(kept, screen.stage.random)
	if screen.phase == screen.Phase.TUTORIAL:
		screen.tutorial.load_next_word()
	return outcome

func run_round_end() -> void:
	screen.phase = screen.Phase.ROUND_END
	screen.skip_requested = false
	var token = screen.generation
	if screen.rules.is_perfect():
		await _celebrate(token)
	else:
		await _review(token)
	if not screen.is_current(token):
		return
	start_next_round()

func start_next_round() -> void:
	board().hide_keep_stack()
	board().go_off()
	board().sign.hide_actor()
	screen.crate_state = screen.CrateState.IDLE
	screen.new_round()
	screen.phase = screen.Phase.IDLE
	if screen.child_picks_letter():
		await screen.open_strip()

func _celebrate(token: int) -> void:
	var rules: SortRules = screen.rules
	board().rabbit_talks()
	var praise = Rr1Assets.SORT_RANDOM_PRAISE[screen.stage.random.randi_range(0, Rr1Assets.SORT_RANDOM_PRAISE.size() - 1)]
	await screen.say(praise, board().head, true)
	if not screen.is_current(token):
		return
	board().head_still()
	var choice = _pick_celebration()
	if choice == CELEBRATION_A:
		await _celebrate_a(token)
	else:
		board().idle_body.hide_actor()
		board().head.hide_actor()
		board().lever.hide_actor()
		var sheet_key = Rr1Assets.SORT_CELEBRATIONS[choice - 1]
		var celebration_position = Rr1Assets.SORT_CELEBRATION_B_POSITION if choice == CELEBRATION_B else Rr1Assets.SORT_CELEBRATION_C_POSITION
		var actor = screen.create_placed_actor(sheet_key, CELEBRATION_LAYER, celebration_position)
		actor.screen_callback.connect(screen._on_sort_callback)
		celebration_actors.append(actor)
		actor.play(FIRST_TRACK)
		if choice == CELEBRATION_B:
			screen.effect(Rr1Assets.SORT_CELEBRATION_B_SOUND)
		await screen.sequence.until(func(): return screen.skip_requested or not actor.is_active() or actor.state == TlcActor.ActorState.HELD)
	if not screen.is_current(token) or rules != screen.rules:
		return
	release_celebration()
	screen.stop_sound()
	board().rabbit_stops_talking()

func _pick_celebration() -> int:
	var choice = screen.stage.random.randi_range(CELEBRATION_A, CELEBRATION_C)
	while choice == screen.module.last_sort_celebration:
		choice = screen.stage.random.randi_range(CELEBRATION_A, CELEBRATION_C)
	screen.module.last_sort_celebration = choice
	return choice

func _celebrate_a(token: int) -> void:
	for ii in CELEBRATION_A_COPIES:
		celebration_actors.append(screen.create_placed_actor(Rr1Assets.SORT_CELEBRATIONS[0], CELEBRATION_A_LAYER, Vector2i.ZERO))
	celebration_actors[0].play(FIRST_TRACK)
	screen.effect(Rr1Assets.SORT_CELEBRATION_A_SOUND)
	var started = [1]
	var start_next_copy = func():
		if started[0] < celebration_actors.size():
			celebration_actors[started[0]].play(FIRST_TRACK)
			started[0] += 1
	await conveyor_run(token, false, start_next_copy)
	var done = func(): return screen.skip_requested or (started[0] >= celebration_actors.size() and not celebration_actors.back().is_active() and screen.is_silent())
	while screen.is_current(token) and not done.call():
		if started[0] < celebration_actors.size() and not celebration_actors[started[0] - 1].is_active():
			start_next_copy.call()
		if not await screen.sequence.wait_ticks(1):
			return

func release_celebration() -> void:
	for actor in celebration_actors:
		screen.release_actor(actor)
	celebration_actors.clear()

func conveyor_run(token: int, reviewing: bool, on_cycle: Callable = Callable()) -> void:
	var rules: SortRules = screen.rules
	var kept_count = rules.kept.size()
	if kept_count == 0:
		return
	if reviewing:
		screen.effect(Rr1Assets.SORT_CONVEYOR_SOUND)
	board().conveyor.play(Rr1Assets.SORT_CONVEYOR_RUN_TRACK)
	var moving_count = kept_count
	if screen.last_decision_kept:
		board().keep_boxes[kept_count - 1].hide_actor()
		moving_count -= 1
	for ii in moving_count:
		var box: TlcActor = board().keep_boxes[ii]
		box.play(Rr1Assets.SORT_KEEP_BOX_EXIT_TRACK_SUM - box.track_index)
	while true:
		if not await screen.sequence.until(func(): return screen.skip_requested or board().conveyor.state == TlcActor.ActorState.HELD):
			return
		if screen.skip_requested or not screen.is_current(token):
			return
		if on_cycle.is_valid():
			on_cycle.call()
		if not board().keep_boxes[0].is_active():
			return
		board().conveyor.resume()
		for box in board().keep_boxes:
			if box.is_active():
				box.resume()
		if reviewing:
			screen.effect(Rr1Assets.SORT_CONVEYOR_SOUND)
		if not await screen.sequence.until(func(): return board().conveyor.state != TlcActor.ActorState.HELD):
			return

func _review(token: int) -> void:
	var rules: SortRules = screen.rules
	if rules.kept.is_empty():
		board().open_tray(rules.trash_mistakes.size())
		await screen.sequence.wait_ticks_unless(Rr1Assets.SORT_TRAY_TICKS, func(): return screen.skip_requested)
		if screen.is_current(token):
			board().close_tray()
		return
	board().rabbit_talks()
	var tray_open = false
	var any_match = rules.kept.any(func(entry): return entry["matched"])
	var finished = true
	if any_match:
		finished = await screen.say_all([Rr1Assets.SORT_RULE_LINES_B[Rr1Assets.SORT_RULE_LINE_FOR_SLOT[rules.pattern_slot]], Rr1Assets.sort_letter_sound(rules.pattern_letter)], board().head, true)
	if finished and screen.is_current(token) and not rules.trash_mistakes.is_empty():
		board().open_tray(rules.trash_mistakes.size())
		tray_open = true
		await screen.sequence.wait_ticks_unless(Rr1Assets.SORT_TRAY_TICKS, func(): return screen.skip_requested)
	if not screen.is_current(token):
		return
	if not screen.skip_requested:
		board().head_still()
		await conveyor_run(token, true)
		await screen.sequence.until(func(): return screen.skip_requested or screen.is_silent())
	if not screen.is_current(token):
		return
	screen.stop_sound()
	if tray_open:
		board().close_tray()
	board().rabbit_stops_talking()
