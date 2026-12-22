class_name RrkCountingLakeScreen
extends RrkCampScreen

const Judge = RrkCountingLakeRules.Judge

const LEAVE_SPOT = "leave"
const ESCAPE_SPOT = "escape"
const SUBMIT_SPOT = "submit"
const GIGGLE_SPOT = "giggle"
const ANIMAL_SPOT = "animal"
const THUNDER_SPOT = "thunder"
const REVEILLE_SPOT = "reveille"
const BOAT_SPOT = "boat"
const MATTIE_SPOT = "mattie"
const LIST_SPOT = "list"
const SPIKE_SPOT = "spike_icon"
const BUOY_SPOT = "buoy_"
const SUPPLY_LIST_SCREEN = "supplies_list"
const LEVEL_SET_SCREEN = "level_set"
const SPIKE_SPEED_SCREEN = "spike_speed"
const PATH_SCREEN = "entrance"
const PRACTICE_SCREEN = "practice"
const REST = "Rest"
const ENTER_SEQUENCE = "Enter"
const WAVE_SEQUENCE = "Wave"
const LEAVE_SEQUENCE = "Leave"
const WINK_SEQUENCE = "Wink"
const GET_TRASH_SEQUENCE = "GetTrash"
const NO_REWARD_SEQUENCE = "NoReward"
const IDLE_BOAT_SEQUENCES = ["Blink", "LookAround"]
const ROUNDS_PER_STAGE = 2
const SPLASH_VANISH_PLACEMENT = 2
const WRONG_BOAT_RESULTS = [Judge.TOO_MANY, Judge.NOT_CLOSE, Judge.WRONG_GROUP, Judge.WRONG_NUMBER, Judge.MORE_GROUPS]
const GOODBYE_LINES = ["MATBYE", "RRBYE", "MATSEEYA"]
const AGAIN_LINE = "RRDOAGAIN%d"
const AGAIN_LINE_VARIANTS = 3
const SPIKE_WIN_LINE = "RRDOAGAINSPIKE"
const COMPLETE_COUNTER = RrkCountingLakeRules.SUPPLIES_PER_LEVEL * RrkCountingLakeRules.LEVEL_COUNT

var path = 5
var rules: RrkCountingLakeRules = null
var board: RrkCountingLakeBoard = null
var talker: RrkCountingLakeTalker = null
var mattie_player: RrkAnimationPlayer = null
var boat_player: RrkAnimationPlayer = null
var splash: RrkAnimationPlayer = null
var gopher: RrkAnimationPlayer = null
var list_player: RrkAnimationPlayer = null
var items: Array = []
var special_item: RrkAnimationPlayer = null
var spike: RrkCountingLakeSpike = null
var intro: RrkCountingLakeIntro = null
var reward: RrkCountingLakeReward = null
var suspend: RrkCountingLakeSuspend = null
var builder: RrkCountingLakeBuilder = null
var seen_speed = 0
var rng = RandomNumberGenerator.new()
var card_round: RrkCountingLakeRound = null
var level = 1
var lake_stage = 0
var rounds_in_stage = 0
var wrong_count = 0
var instruct = false
var locked = false
var leaving = false
var idle_elapsed = 0
var _frozen = false

func enter() -> void:
	allows_pop = true
	pool = module.host.use_sound_pool()
	pool.finished.connect(_on_sound_finished)
	rng.randomize()
	rules = RrkCountingLakeRules.new(rng)
	show_scene(RrkAssets.COUNTING_LAKE_BACKGROUND, RrkAssets.COUNTING_LAKE_BACKGROUND)
	level = session().level(path)
	lake_stage = 0 if session().practice else RrkCountingLakeRules.stage_for(session().counter(path))
	builder = RrkCountingLakeBuilder.new(self)
	builder.build_props()
	builder.build_characters()
	board = RrkCountingLakeBoard.new(self)
	spike = RrkCountingLakeSpike.new(self)
	spike.build(RrkAssets.COUNTING_LAKE_DEPTH_BASE - RrkAssets.COUNTING_LAKE_SPIKE_LAYER, RrkAssets.COUNTING_LAKE_DEPTH_BASE - RrkAssets.COUNTING_LAKE_SPIKE_COVER_LAYER)
	spike.on_win = _on_spike_won
	intro = RrkCountingLakeIntro.new(self)
	reward = RrkCountingLakeReward.new(self)
	reward.build()
	seen_speed = session().spike_speed()
	builder.build_hotspots()
	refresh_music()
	instruct = true
	_deal()
	var steps: Array = [RrkCountingLakeTalker.play_step(mattie_player, ENTER_SEQUENCE, [[boat_player, WAVE_SEQUENCE]])]
	if intro.welcome_due():
		session().mark_intro_played(path)
		steps += intro.welcome_steps()
	_run(steps + intro.prompt_steps(true))

func exit() -> void:
	if pool != null and pool.finished.is_connected(_on_sound_finished):
		pool.finished.disconnect(_on_sound_finished)
	if talker != null:
		talker.stop()
	if pool != null:
		pool.stop_all()
	var music = module.host.music_player
	if music != null:
		music.stop()
	if intro != null:
		intro.end_demo()
	if reward != null:
		reward.release()
	if board != null:
		board.clear()
	free_players()
	board = null
	spike = null
	intro = null
	reward = null
	talker = null
	mattie_player = null
	boat_player = null

func set_frozen(frozen: bool) -> void:
	super(frozen)
	if spike != null:
		spike.sync_pause(frozen)
		suspend.apply(frozen, board, spike)
	if _frozen and not frozen:
		refresh_music()
		_apply_overlay_results()
	_frozen = frozen

func handle_back() -> void:
	if locked or leaving:
		return
	_leave_now()

func on_tick() -> void:
	if leaving or talker == null or flow.top_screen() != self:
		return
	board.on_tick()
	intro.on_tick(TlcSequence.MILLISECONDS_PER_TICK)
	reward.on_tick()
	if locked:
		idle_elapsed = 0
		return
	_apply_overlay_results()
	if locked:
		return
	idle_elapsed += TlcSequence.MILLISECONDS_PER_TICK
	if idle_elapsed >= RrkAssets.COUNTING_LAKE_IDLE_MILLISECONDS:
		idle_elapsed = 0
		idle(rng.randi_range(0, IDLE_BOAT_SEQUENCES.size() - 1))

func on_hotspot(spot_name: String) -> void:
	if leaving or talker == null:
		return
	idle_elapsed = 0
	if locked:
		return
	if reward.offering:
		_answer_owl(spot_name)
		return
	match spot_name:
		ESCAPE_SPOT:
			_leave_now()
		LEAVE_SPOT:
			_run(RrkCountingLakeTalker.line_steps(GOODBYE_LINES) + [RrkCountingLakeTalker.play_step(mattie_player, LEAVE_SEQUENCE), RrkCountingLakeTalker.call_step(_leave_now)])
		SUBMIT_SPOT, BOAT_SPOT:
			_submit()
		MATTIE_SPOT:
			_run(intro.prompt_steps(false))
		LIST_SPOT:
			module.show_screen(LEVEL_SET_SCREEN if session().practice else SUPPLY_LIST_SCREEN, path)
		SPIKE_SPOT:
			module.show_screen(SPIKE_SPEED_SCREEN)
		GIGGLE_SPOT:
			play_effect(_any(RrkAssets.CAMP_COMMON_GIGGLE_SOUNDS))
		ANIMAL_SPOT:
			play_sound_name("FXANIMAL%d" % rng.randi_range(1, RrkAssets.COUNTING_LAKE_ANIMAL_SOUND_COUNT))
		THUNDER_SPOT:
			play_sound_name("FXTHUNDER")
		REVEILLE_SPOT:
			play_sound_name("FXREVILLE")
		_:
			if spot_name.begins_with(BUOY_SPOT):
				play_sound_name("FXHORN")
			elif spot_name.begins_with(RrkCountingLakeBoard.SPOT_PREFIX):
				_click_piece(int(spot_name.trim_prefix(RrkCountingLakeBoard.SPOT_PREFIX)))

func idle(draw: int) -> void:
	if locked or leaving or talker == null:
		return
	if reward.offering:
		reward.idle()
		return
	boat_player.play_sequence(IDLE_BOAT_SEQUENCES[draw])
	var boat = rules.boat_pieces(card_round)
	if boat.is_empty() or not WRONG_BOAT_RESULTS.has(rules.judge(card_round)):
		return
	var put_back = "MATPUTBACKTRASH" if level == 1 else "MATPUTBACKGROUP"
	_run(RrkCountingLakeTalker.line_steps([put_back] + RrkCountingLakeRules.prompt_lines(card_round)) + [RrkCountingLakeTalker.play_step(mattie_player, WINK_SEQUENCE)])

func refresh_music() -> void:
	var music = module.host.use_music_player()
	var key = RrkAssets.counting_lake_sound("BACKGROUND")
	if not session().music_enabled():
		music.stop()
	elif music.current_key() != key or music.is_idle():
		music.play(key, true)

func play_effect(key: String) -> int:
	played_clips.append(key)
	return pool.play(key)

func play_sound_name(sound_name: String) -> int:
	return play_effect(RrkAssets.counting_lake_sound(sound_name))

func submit() -> void:
	_submit()

func _deal() -> void:
	var previous = card_round.kind if card_round != null else -1
	card_round = rules.deal(level, lake_stage, previous)
	board.deal(card_round, RrkCountingLakeRules.layout_for(level, lake_stage))
	wrong_count = 0
	play_sound_name("TRASHBUBBLEUP")

func run_steps(steps: Array, done: Callable = Callable()) -> void:
	_run(steps, done)

func set_stage(stage_number: int) -> void:
	lake_stage = stage_number

func next_board(again: bool = false, ready: bool = false) -> void:
	_deal()
	var steps: Array = []
	if again:
		steps.append(RrkCountingLakeTalker.line_step(AGAIN_LINE % rng.randi_range(1, AGAIN_LINE_VARIANTS)))
	_run(steps + intro.prompt_steps(ready))

func after_prompt() -> void:
	spike.start(session().spike_speed(), level, lake_stage)

func start_new_level() -> void:
	level = session().level(path)
	lake_stage = RrkCountingLakeRules.stage_for(session().counter(path))
	rounds_in_stage = 0
	instruct = true
	refresh_items()
	next_board(false, true)

func ensure_special_item() -> RrkAnimationPlayer:
	if special_item == null:
		special_item = builder.sheet(RrkAssets.COUNTING_LAKE_SPECIAL_ITEM, RrkAssets.COUNTING_LAKE_SPECIAL_ITEM_LAYER)
		special_item.set_placed_position(RrkAssets.COUNTING_LAKE_SPECIAL_ITEM_POSITION)
		special_item.visible = false
	return special_item

func leave_to(screen_name: String, target_path: int = 0) -> void:
	if leaving or talker == null:
		return
	leaving = true
	locked = true
	talker.stop()
	pool.stop_all()
	module.replace_screen(screen_name, target_path)

func _run(steps: Array, done: Callable = Callable()) -> void:
	locked = true
	hotspots.input_locked = true
	talker.run(steps, _unlock.bind(done))

func _unlock(done: Callable) -> void:
	locked = false
	hotspots.input_locked = false
	if done.is_valid():
		done.call()

func _click_piece(index: int) -> void:
	if index >= board.entries.size():
		return
	play_sound_name("TRASHCLICK%d" % rng.randi_range(1, RrkAssets.COUNTING_LAKE_TRASH_CLICK_COUNT))
	if not board.move(index):
		play_sound_name("FULLDUMP")

func _submit() -> void:
	if locked or leaving or talker == null:
		return
	spike.hold()
	var result = rules.judge(card_round)
	var feedback = RrkCountingLakeRules.feedback_lines(card_round, result, rng.randi_range(0, RrkCountingLakeLines.CORRECT_VARIANTS - 1))
	var steps = RrkCountingLakeTalker.line_steps(feedback)
	if result == Judge.RIGHT:
		_run(steps + _counting_steps() + _get_trash_steps() + [RrkCountingLakeTalker.call_step(_finish_round)])
		return
	var step = RrkCountingLakeRules.wrong_step(wrong_count, result, level)
	wrong_count = step.count
	if step.instruct:
		instruct = true
	if step.clear:
		board.return_all()
	_run(steps + intro.prompt_steps(false))

func _counting_steps() -> Array:
	var steps: Array = []
	for line in rules.count_lines(card_round):
		steps.append(RrkCountingLakeTalker.line_step(line.line, line.outline))
	return steps

func _get_trash_steps() -> Array:
	return [
		RrkCountingLakeTalker.call_step(func(): splash.visible = true),
		RrkCountingLakeTalker.play_step(boat_player, GET_TRASH_SEQUENCE, [[splash, GET_TRASH_SEQUENCE]]),
		RrkCountingLakeTalker.call_step(board.clear_outlines),
	]

func _finish_round() -> void:
	rounds_in_stage += 1
	if rounds_in_stage < ROUNDS_PER_STAGE:
		next_board()
		return
	rounds_in_stage = 0
	var complete = session().counter(path) >= COMPLETE_COUNTER
	var old_stage = lake_stage
	reward.run_stage_end(RrkCountingLakeRules.stage_end(old_stage, session().practice, complete), old_stage)

func _on_spike_won() -> void:
	if leaving or talker == null:
		return
	intro.end_demo()
	var steps: Array = [RrkCountingLakeTalker.call_step(board.clear), RrkCountingLakeTalker.line_step(SPIKE_WIN_LINE)]
	steps += spike.dump_steps()
	steps.append(RrkCountingLakeTalker.call_step(_reset_after_spike))
	steps += spike.rows_back_steps()
	_run(steps, next_board.bind(false, true))

func _reset_after_spike() -> void:
	rounds_in_stage = 0
	lake_stage = RrkCountingLakeRules.stage_after_spike(lake_stage)

func _answer_owl(spot_name: String) -> void:
	if spot_name == RrkCountingLakeReward.OWL_SPOT:
		reward.accept()
	elif spot_name == RrkCountingLakeReward.DECLINE_SPOT:
		reward.decline()
	elif spot_name == ESCAPE_SPOT:
		_leave_now()

func _apply_overlay_results() -> void:
	if leaving or talker == null:
		return
	var speed = session().spike_speed()
	if speed != seen_speed:
		seen_speed = speed
		intro.end_demo()
		var steps: Array = []
		if spike.is_shown():
			steps = spike.dump_steps() + [RrkCountingLakeTalker.call_step(spike.reset)]
		rounds_in_stage = 0
		_run(steps, next_board.bind(false, true))
	elif session().practice and session().level(path) != level:
		intro.end_demo()
		level = session().level(path)
		lake_stage = 0
		rounds_in_stage = 0
		instruct = true
		spike.reset()
		refresh_items()
		next_board(false, true)

func refresh_items() -> void:
	var counter = session().counter(path)
	var practice = session().practice
	for ii in items.size():
		items[ii].show_cel(level - 1)
		items[ii].visible = not practice and ii < counter - RrkCountingLakeRules.SUPPLIES_PER_LEVEL * level + RrkCountingLakeRules.SUPPLIES_PER_LEVEL
	if list_player != null:
		list_player.show_cel(level - 1)

func on_line_started(step: Dictionary) -> void:
	intro.on_line_started(step.line)
	if step.outline == -2:
		return
	board.clear_outlines()
	if step.line == "RRMAKESGROUPOF":
		board.add_total(card_round.total)
	elif step.outline >= 0:
		board.outline(board.boat_entry(rules.boat_pieces(card_round)[step.outline]))
	elif not board.extras.is_empty():
		board.outline(board.extras[0])

func on_splash_placement(sequence_name: String, index: int) -> void:
	if sequence_name == GET_TRASH_SEQUENCE and index == SPLASH_VANISH_PLACEMENT:
		board.hide_boat()

func on_splash_finished(_sequence_name: String) -> void:
	splash.visible = false

func _leave_now() -> void:
	if leaving or talker == null:
		return
	leaving = true
	locked = true
	talker.stop()
	pool.stop_all()
	if session().practice:
		module.replace_screen(PRACTICE_SCREEN)
	elif not module.return_from_site():
		module.replace_screen(PATH_SCREEN, path)

func _any(keys: Array) -> String:
	return keys[rng.randi_range(0, keys.size() - 1)]

func _on_sound_finished(finished_handle: int, _key: String) -> void:
	if talker == null or leaving:
		return
	talker.on_sound_finished(finished_handle)
