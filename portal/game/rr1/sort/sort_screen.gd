extends Rr1Screen

const SortRound = preload("res://game/rr1/sort/sort_round.gd")
const SortTutorial = preload("res://game/rr1/sort/sort_tutorial.gd")
const SortStrip = preload("res://game/rr1/sort/sort_strip.gd")

enum Phase { ENTRY, INTRO, INSTRUCTIONS, TUTORIAL, GO, DECIDING, ROUND_END, TALKING, STRIP, IDLE }
enum CrateState { IDLE, ARRIVING, WAITING, KEEPING, TRASHING }
enum Decision { NONE, KEEP, TRASH }

const TRASH_SPOT = "trash"
const KEEP_SPOT = "keep"
const RABBIT_SPOT = "rabbit"
const MAT_SPOT = "mat"
const GO_SPOT = "go"
const SIGN_SPOT = "sign"
const PLAY_GAME_SPOT = "play_game"
const BASE_SPOTS = [TRASH_SPOT, KEEP_SPOT, RABBIT_SPOT, MAT_SPOT, GO_SPOT, SIGN_SPOT]
const STRIP_KEPT_SPOTS = [RABBIT_SPOT, MAT_SPOT]
const DEMO_KEYS = [KEY_D, KEY_E, KEY_M, KEY_O]
const EFFECT_PRIORITY = 5

var board: SortBoard = null
var round_flow: SortRound = null
var tutorial: SortTutorial = null
var strip: SortStrip = null
var rules: SortRules = null
var level = 1
var phase = Phase.ENTRY
var crate_state = CrateState.IDLE
var lever_running = false
var pending_decision = Decision.NONE
var pending_click = ""
var skip_requested = false
var help_requested = false
var timer_armed = false
var timer_ticks = 0
var chosen_letter = ""
var used_words: Array = []
var generation = 0
var clicked_during_intro = false
var last_decision_kept = false
var decision_count = 0
var _panel_open = false
var _panel_level = 1
var _panel_who_picks = Rr1Session.SORT_RABBIT_PICKS
var _demo_key_count = 0

func enter() -> void:
	show_scene(Rr1Assets.SORT_PALETTE, Rr1Assets.SORT_BACKGROUND)
	board = SortBoard.create(self, _on_sort_callback)
	round_flow = SortRound.new()
	round_flow.screen = self
	tutorial = SortTutorial.new()
	tutorial.screen = self
	strip = SortStrip.new()
	strip.screen = self
	hotspots.add_rect(TRASH_SPOT, Rr1Assets.SORT_TRASH_RECT)
	hotspots.add_rect(KEEP_SPOT, Rr1Assets.SORT_KEEP_RECT)
	hotspots.add_rect(RABBIT_SPOT, Rr1Assets.SORT_RABBIT_RECT)
	hotspots.add_rect(MAT_SPOT, Rr1Assets.SORT_MAT_RECT)
	hotspots.add_rect(GO_SPOT, Rr1Assets.SORT_GO_RECT)
	hotspots.add_rect(SIGN_SPOT, Rr1Assets.SORT_SIGN_RECT)
	level = module.sort_level()
	if level != Rr1Session.MIN_LEVEL:
		module.session.set_sort_tutorial_pending(false)
	new_round()
	start_script(_run_entry)

func exit() -> void:
	stop_sound()
	if board != null:
		board.release_ink_rects()
	module.session.save()

func control_panel_context() -> String:
	return Rr1Module.SORT_ACTIVITY

func play_help() -> void:
	help_requested = true

func who_picks() -> int:
	return module.session.sort_who_picks()

func rabbit_picks() -> bool:
	return who_picks() == Rr1Session.SORT_RABBIT_PICKS or level == SortRules.LEVEL_COUNT

func child_picks_letter() -> bool:
	return not rabbit_picks()

func crate_on_machine() -> bool:
	return crate_state == CrateState.ARRIVING or crate_state == CrateState.WAITING

func is_accepting() -> bool:
	return phase == Phase.IDLE and not lever_running and crate_state <= CrateState.WAITING and not _panel_open

func can_act() -> bool:
	return is_accepting() or (phase == Phase.STRIP and strip.waiting)

func is_current(token: int) -> bool:
	return token == generation and not sequence.is_cancelled()

func new_round() -> void:
	rules = SortRules.start_round(level, chosen_letter, module.sort_words(), module.sort_masks(), stage.random, used_words)

func effect(key: String) -> void:
	var channel = sound_channel()
	if channel != null:
		channel.stop()
		channel.play(key, EFFECT_PRIORITY, TlcSoundChannel.Category.EFFECT)

func speak(key: String) -> void:
	stop_sound()
	start_line(key)

func is_silent() -> bool:
	var channel = sound_channel()
	return channel == null or not channel.is_playing()

func say(key: String, speaker: TlcActor, cuttable: bool) -> bool:
	if sequence.is_cancelled() or (cuttable and skip_requested):
		return false
	speak(key)
	if speaker != null:
		speaker.play(Rr1Assets.SheetTrack.FIRST)
	if not await sequence.until(func(): return is_silent() or (cuttable and skip_requested)):
		return false
	return not (cuttable and skip_requested)

func say_all(keys: Array, speaker: TlcActor, cuttable: bool) -> bool:
	for key in keys:
		if not await say(key, speaker, cuttable):
			return false
	return true

func on_tick() -> void:
	if not is_top_screen():
		return
	if _panel_open:
		_panel_open = false
		_panel_returned()
	board.sync_text(rules)
	_tick_crate()
	if not can_act():
		return
	skip_requested = false
	if help_requested:
		help_requested = false
		_run_help()
	elif pending_click != "":
		var spot_name = pending_click
		pending_click = ""
		_act(spot_name)

func _tick_crate() -> void:
	if crate_state == CrateState.ARRIVING and board.arriving.state == TlcActor.ActorState.HELD:
		crate_state = CrateState.WAITING
		timer_ticks = 0
	if crate_state != CrateState.WAITING:
		return
	var ready = phase == Phase.IDLE and not lever_running
	if pending_decision != Decision.NONE:
		if ready:
			var kept = pending_decision == Decision.KEEP
			pending_decision = Decision.NONE
			round_flow.play_decision(kept)
		return
	if not timer_armed or module.session.is_sort_speed_off() or phase != Phase.IDLE:
		return
	timer_ticks += 1
	if timer_ticks >= Rr1Assets.SORT_SPEED_TIMEOUT_TICKS[module.session.sort_speed]:
		timer_armed = false
		pending_decision = Decision.TRASH

func options_spot() -> String:
	return MAT_SPOT

func on_hotspot(spot_name: String) -> void:
	if phase == Phase.INTRO:
		clicked_during_intro = true
	if phase == Phase.TUTORIAL:
		if spot_name == PLAY_GAME_SPOT:
			skip_requested = true
		return
	if (spot_name == KEEP_SPOT or spot_name == TRASH_SPOT) and crate_on_machine() and pending_decision == Decision.NONE:
		pending_decision = Decision.KEEP if spot_name == KEEP_SPOT else Decision.TRASH
		timer_armed = false
		if not is_accepting():
			skip_requested = true
		return
	if can_act():
		_act(spot_name)
		return
	pending_click = spot_name
	skip_requested = true

func on_key(keycode: Key) -> void:
	if keycode == KEY_ESCAPE:
		module.session.save()
		module.show_station_hub()
	elif keycode == KEY_F1:
		if phase != Phase.TUTORIAL:
			play_help()
	elif is_accepting() and keycode == DEMO_KEYS[_demo_key_count]:
		_demo_key_count += 1
		if _demo_key_count == DEMO_KEYS.size():
			_demo_key_count = 0
			tutorial.run()
	else:
		_demo_key_count = 1 if keycode == DEMO_KEYS[0] else 0

func _act(spot_name: String) -> void:
	if strip.is_tile_spot(spot_name):
		if phase == Phase.STRIP:
			strip.pick(strip.tile_index_of(spot_name))
		return
	if spot_name == RABBIT_SPOT:
		_run_rabbit()
	elif spot_name == MAT_SPOT:
		_open_panel()
	elif not is_accepting():
		return
	elif spot_name == GO_SPOT:
		if rabbit_picks() and not board.is_go_lit():
			round_flow.run_go()
	elif spot_name == SIGN_SPOT:
		if crate_on_machine():
			_run_lines([Rr1Assets.sort_letter_sound(rules.pattern_letter)], false)

func _on_sort_callback(code: int, event: TlcAnimationEvent) -> void:
	if code == Rr1Assets.SORT_CALLBACK_RELEASE_WORD:
		round_flow.crate_arrives()
	elif code == Rr1Assets.SORT_CALLBACK_PLAY_SOUND:
		effect(Rr1Assets.sort_callback_sound(event.offset_x))

func set_base_spots(enabled: bool, kept_spots: Array = []) -> void:
	for spot_name in BASE_SPOTS:
		hotspots.set_enabled(spot_name, enabled or kept_spots.has(spot_name))

func _run_entry() -> void:
	pending_click = ""
	if not module.session.sort_tutorial_pending() and level != module.last_sort_level:
		await run_level_instructions()
	else:
		await _run_intro()

func _run_intro() -> void:
	phase = Phase.INTRO
	clicked_during_intro = false
	var pending = module.session.sort_tutorial_pending()
	var lines = Rr1Assets.SORT_FIRST_VISIT_INTRO if pending else [Rr1Assets.SORT_RETURN_INTRO_LINES[stage.random.randi_range(0, Rr1Assets.SORT_RETURN_INTRO_LINES.size() - 1)]]
	board.rabbit_talks()
	if not await say_all(lines, board.head, false):
		return
	board.rabbit_stops_talking()
	if pending and not clicked_during_intro:
		module.session.set_sort_tutorial_pending(false)
		module.session.save()
		pending_click = ""
		await tutorial.run()
		return
	phase = Phase.IDLE
	if child_picks_letter():
		await open_strip()

func run_level_instructions() -> void:
	phase = Phase.INSTRUCTIONS
	skip_requested = false
	generation += 1
	level = module.sort_level()
	module.last_sort_level = level
	chosen_letter = ""
	reset_machine()
	new_round()
	board.rabbit_talks()
	var lines = [Rr1Assets.SORT_LEVEL_INSTRUCTIONS[level - 1], Rr1Assets.SORT_LEVEL_SUMMARY[level - 1], Rr1Assets.SORT_KEEP_REMINDER, Rr1Assets.SORT_LEVEL_WRAP_UP]
	var token = generation
	await say_all(lines, board.head, true)
	if not is_current(token):
		return
	stop_sound()
	board.rabbit_stops_talking()
	board.go_off()
	phase = Phase.IDLE
	if child_picks_letter():
		await open_strip()

func reset_machine() -> void:
	lever_running = false
	crate_state = CrateState.IDLE
	pending_decision = Decision.NONE
	timer_armed = false
	board.hide_crates()
	board.close_chute()
	board.sign.hide_actor()
	board.hide_keep_stack()
	board.go_off()

func _run_lines(keys: Array, cuts_timer: bool) -> void:
	var resume_phase = phase
	phase = Phase.TALKING
	skip_requested = false
	if cuts_timer:
		timer_armed = false
	board.rabbit_talks()
	var finished = await say_all(keys, board.head, true)
	if sequence.is_cancelled():
		return
	if not finished:
		stop_sound()
	board.rabbit_stops_talking()
	board.help_colors = false
	phase = resume_phase

func _no_crate_line(help: bool) -> String:
	if rabbit_picks():
		return Rr1Assets.SORT_NO_CRATE_LINE
	return Rr1Assets.SORT_NO_CRATE_HELP_CHILD_PICKS if help else Rr1Assets.SORT_NO_CRATE_RABBIT_CHILD_PICKS

func _run_rabbit() -> void:
	if phase == Phase.INSTRUCTIONS:
		return
	if crate_on_machine():
		await _run_lines(Rr1Assets.SORT_RABBIT_CRATE_LINES[level - 1], true)
	else:
		await _run_lines([_no_crate_line(false)], false)

func _run_help() -> void:
	if not crate_on_machine():
		await _run_lines([_no_crate_line(true)], false)
		return
	board.help_colors = true
	var lines = Rr1Assets.SORT_HELP_MATCH_LINES[level - 1] if rules.current_matches() else Rr1Assets.SORT_HELP_NO_MATCH_LINES_BY_SLOT[rules.pattern_slot]
	await _run_lines(lines, true)

func _open_panel() -> void:
	_panel_level = level
	_panel_who_picks = who_picks()
	timer_armed = false
	_panel_open = true
	module.open_control_panel(Rr1Module.SORT_ACTIVITY)

func _panel_returned() -> void:
	if module.sort_level() != _panel_level:
		help_requested = false
		close_strip()
		await run_level_instructions()
		return
	if who_picks() == _panel_who_picks:
		return
	generation += 1
	close_strip()
	reset_machine()
	chosen_letter = ""
	new_round()
	await _run_lines([_no_crate_line(false)], false)
	if child_picks_letter():
		await open_strip()

func open_strip() -> void:
	await strip.open()

func close_strip() -> void:
	strip.close()
