extends RefCounted

const FIRST_TRACK = Rr1Assets.SheetTrack.FIRST
const TUTORIAL_LEVEL = 1

var screen = null
var word_order: Array[int] = []
var bar: TlcInkRect = null

func board() -> SortBoard:
	return screen.board

func tutorial_rules() -> SortRules:
	var data: Dictionary = screen.module.sort_tutorial_data()
	var pattern: String = data.get("pattern", "")
	var rules = SortRules.new()
	rules.level = TUTORIAL_LEVEL
	rules.words = data.get("words", []).duplicate()
	rules.used = []
	rules.used.resize(rules.words.size())
	rules.used.fill(true)
	for ii in pattern.length():
		if pattern[ii] != SortRules.BLANK:
			rules.pattern_slot = ii
			rules.pattern_letter = pattern[ii]
	rules.current_word_index = 0
	return rules

func load_next_word() -> void:
	var rules: SortRules = screen.rules
	rules.current_word_index = mini(word_order.size(), rules.words.size() - 1)

func run() -> void:
	screen.phase = screen.Phase.TUTORIAL
	screen.skip_requested = false
	screen.help_requested = false
	screen.pending_click = ""
	screen.generation += 1
	word_order.clear()
	screen.set_base_spots(false)
	screen.hotspots.add_rect(screen.PLAY_GAME_SPOT, Rr1Assets.SORT_PLAY_GAME_RECT)
	screen.reset_machine()
	board().mat_head_still()
	board().play_button.play(FIRST_TRACK)
	board().go_lit()
	screen.rules = tutorial_rules()
	board().show_sign()
	screen.round_flow.pull_lever()
	if await _steps() and await _until(screen.is_silent):
		board().gesture_body.resume()
	await _cleanup()

func _until(condition: Callable) -> bool:
	if not await screen.sequence.until(func(): return screen.skip_requested or condition.call()):
		return false
	return not screen.skip_requested

func _mat(key: String) -> bool:
	return await screen.say(key, board().mat_head, true)

func _low(key: String) -> bool:
	return await screen.say(key, board().low_head, true)

func _crate_ready() -> bool:
	return screen.crate_state == screen.CrateState.WAITING and not screen.lever_running

func _steps() -> bool:
	var lines = Rr1Assets.SORT_TUTORIAL_LINES
	if not await _until(_crate_ready):
		return false
	board().show_gesturing_rabbit()
	if not await _mat(lines[0]):
		return false
	board().mat_head_still()
	board().help_colors = true
	if not await _mat(lines[1]):
		return false
	board().mat.resume()
	board().mat_head_still()
	board().low_rabbit_talks()
	if not await _low(lines[2]):
		return false
	board().mat.resume()
	if not await _until(func(): return board().gesture_body.state == TlcActor.ActorState.HELD):
		return false
	board().gesture_body.resume()
	board().low_head.show_still(FIRST_TRACK)
	board().help_colors = false
	if not await _mat(lines[3]):
		return false
	board().mat.resume()
	board().gesture_body.resume()
	bar = board().add_ink_rect(Rr1Assets.SORT_TUTORIAL_BAR, Rr1Assets.SORT_HIGHLIGHT_INK, true)
	if not await _until(screen.is_silent):
		return false
	board().mat_head_still()
	if not await _decide(true):
		return false
	if not await _until(_crate_ready):
		return false
	board().mat_head_still()
	board().low_rabbit_talks()
	if not await _low(lines[4]):
		return false
	board().help_colors = false
	board().low_head.show_still(FIRST_TRACK)
	board().mat.resume()
	if not await _mat(lines[5]):
		return false
	board().mat.resume()
	if not await _mat(lines[6]):
		return false
	board().mat_head_still()
	if not await _decide(false):
		return false
	if not await _until(_crate_ready):
		return false
	board().mat_head_still()
	board().low_rabbit_talks()
	board().mat.resume()
	board().gesture_body.resume()
	board().help_colors = true
	if not await _low(lines[7]):
		return false
	board().help_colors = false
	board().low_head.show_still(FIRST_TRACK)
	board().gesture_body.resume()
	return true

func _decide(kept: bool) -> bool:
	var token = screen.generation
	word_order.append(screen.rules.current_word_index)
	if not await screen.round_flow.decide_crate(kept) or not screen.is_current(token) or screen.skip_requested:
		return false
	screen.crate_state = screen.CrateState.IDLE
	screen.round_flow.start_arriving()
	return true

func _cleanup() -> void:
	if screen.sequence.is_cancelled():
		return
	screen.stop_sound()
	screen.generation += 1
	board().remove_ink_rect(bar)
	bar = null
	board().gesture_body.hide_actor()
	board().low_head.hide_actor()
	board().mat_head_still()
	board().set_layer(board().mat, SortBoard.MAT_LAYER)
	board().mat.show_still(FIRST_TRACK)
	board().play_button.resume()
	screen.chosen_letter = ""
	screen.new_round()
	board().hide_crates()
	board().sign.hide_actor()
	board().keep_boxes[0].hide_actor()
	board().help_colors = false
	board().gears.show_still(FIRST_TRACK)
	board().go_off()
	board().rabbit_stops_talking()
	screen.lever_running = false
	screen.crate_state = screen.CrateState.IDLE
	screen.pending_decision = screen.Decision.NONE
	screen.timer_armed = false
	var play_button = board().play_button
	await screen.sequence.until(func(): return not play_button.is_active() or play_button.state == TlcActor.ActorState.HELD)
	if screen.sequence.is_cancelled():
		return
	play_button.hide_actor()
	screen.hotspots.remove(screen.PLAY_GAME_SPOT)
	screen.set_base_spots(true)
	screen.skip_requested = false
	screen.phase = screen.Phase.IDLE
	await screen._run_lines([screen._no_crate_line(false)], false)
	if screen.phase == screen.Phase.IDLE and screen.child_picks_letter():
		await screen.open_strip()
