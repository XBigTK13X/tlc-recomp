class_name RrkCountingLakeReward
extends RefCounted

const OWL_SPOT = "owl"
const DECLINE_SPOT = "owl_decline"
const OWL_RIDE_SCREEN = "owl_ride"
const CLOSING_SCREEN = "closing"
const REWARD_SEQUENCE = "Reward"
const NO_REWARD_SEQUENCE = "NoReward"
const EXIT_LEVEL_SEQUENCE = "ExitLevel"
const EXIT_PREFIX = "Exit"
const FISH_SEQUENCES = ["ThankYou1", "ThankYou2"]
const FLY_IN_SEQUENCE = "FlyIn"
const FLY_AWAY_SEQUENCE = "FlyAway"
const FLUTTER_SEQUENCE = "Flutter"
const TALK_SEQUENCE = "Talk"
const REST_SEQUENCE = "Rest"
const ROW_AWAY_SEQUENCE = "RowAway"
const ROW_BACK_SEQUENCE = "RowBack"
const SORT_SEQUENCE = "Sort"
const RECYCLE_LINE = "RRRECYCLE%d"
const RECYCLE_SORT_LINE = "RRRECYCLESORT"
const SING_LINE = "RRSINGSONG"
const RECYCLE_VARIANTS = 3
const EXIT_VARIANTS = 3
const GOPHER_TAKE_LINES = {1: "MATGOPHERTAKERAFT", 2: "MATGOPHERTAKE", 3: "MATGOPHERTAKESNORKLE", 4: "MATGOPHERTAKE"}

var screen: RrkCountingLakeScreen = null
var fish: Array = []
var owl: RrkAnimationPlayer = null
var offering = false
var owl_elapsed = 0
var pending_item: RrkAnimationPlayer = null
var cut: RrkCountingLakeCut = null

func _init(owner_screen: RrkCountingLakeScreen) -> void:
	screen = owner_screen
	cut = RrkCountingLakeCut.new(screen)

func build() -> void:
	for sequence_name in FISH_SEQUENCES:
		var player = screen.load_sheet(RrkAssets.COUNTING_LAKE_FISH, RrkAssets.COUNTING_LAKE_DEPTH_BASE - RrkAssets.COUNTING_LAKE_FISH_LAYER)
		var placement: Dictionary = player.sequences[sequence_name].placements[0]
		player.set_placed_position(Vector2i(int(placement.x), int(placement.y)))
		player.visible = false
		fish.append(player)

func run_stage_end(end: Dictionary, old_stage: int) -> void:
	var raced = screen.spike.is_shown()
	var steps: Array = []
	if end.spike_reset:
		steps += screen.spike.rows_back_steps()
	var level_end = bool(end.level_end)
	var done: Callable = screen.next_board.bind(raced and bool(end.spike_reset), true)
	if level_end:
		screen.instruct = true
	if not end.reward:
		steps += _gopher_steps(NO_REWARD_SEQUENCE)
		screen.set_stage(int(end.stage))
		if level_end:
			done = screen.next_board.bind(false, true)
		screen.run_steps(steps, done)
		return
	var level = screen.level
	var reward_stage = old_stage + 1
	var session = screen.session()
	var bonus = RrkCountingLakeRules.bonus_due(level, session.bonus(screen.path) > 0, session.practice)
	steps += _recycle_steps()
	steps.append(RrkCountingLakeTalker.call_step(_award.bind(reward_stage, bonus)))
	steps += _gopher_steps(REWARD_SEQUENCE, false)
	if bonus:
		steps.append(RrkCountingLakeTalker.call_step(func(): screen.gopher.visible = false))
		steps += cut.steps()
		steps.append(RrkCountingLakeTalker.line_step(SING_LINE))
		screen.set_stage(0)
		screen.run_steps(steps, _after_bonus.bind(raced))
		return
	steps += RrkCountingLakeTalker.line_steps(RrkCountingLakeRules.reward_lines(level, reward_stage))
	if level_end:
		steps.append(RrkCountingLakeTalker.line_step(GOPHER_TAKE_LINES[level]))
		steps += _gopher_steps(EXIT_LEVEL_SEQUENCE)
		screen.set_stage(0)
		screen.run_steps(steps, _after_level_end)
		return
	steps += _gopher_steps(EXIT_PREFIX + str(screen.rng.randi_range(1, EXIT_VARIANTS)))
	screen.set_stage(int(end.stage))
	screen.run_steps(steps, done)

func on_gopher_placement(sequence_name: String, index: int) -> void:
	if sequence_name == REWARD_SEQUENCE and index == RrkAssets.COUNTING_LAKE_GOPHER_ITEM_PLACEMENT and pending_item != null:
		pending_item.visible = true
	elif sequence_name == EXIT_LEVEL_SEQUENCE and index == RrkAssets.COUNTING_LAKE_GOPHER_HIDE_PLACEMENT:
		for item in screen.items:
			item.visible = false

func on_tick() -> void:
	if not offering:
		return
	owl_elapsed += TlcSequence.MILLISECONDS_PER_TICK
	if owl_elapsed >= RrkAssets.COUNTING_LAKE_OWL_MILLISECONDS:
		decline()

func idle() -> void:
	if owl != null and offering:
		owl.play_sequence(FLUTTER_SEQUENCE)

func accept() -> void:
	_close_offer()
	screen.leave_to(OWL_RIDE_SCREEN, screen.path)

func decline() -> void:
	_close_offer()
	var steps = [RrkCountingLakeTalker.play_step(owl, FLY_AWAY_SEQUENCE), RrkCountingLakeTalker.call_step(_free_owl)]
	screen.run_steps(steps, screen.start_new_level)

func release() -> void:
	_close_offer()
	_free_owl()
	cut.clear()

func _gopher_steps(sequence_name: String, hide_after: bool = true) -> Array:
	var steps = [
		RrkCountingLakeTalker.call_step(func(): screen.gopher.visible = true),
		RrkCountingLakeTalker.play_step(screen.gopher, sequence_name),
	]
	if hide_after:
		steps.append(RrkCountingLakeTalker.call_step(func(): screen.gopher.visible = false))
	return steps

func _recycle_steps() -> Array:
	var boat = screen.boat_player
	return [
		RrkCountingLakeTalker.call_step(func(): _show_fish(true)),
		RrkCountingLakeTalker.play_step(fish[0], FISH_SEQUENCES[0], [[fish[1], FISH_SEQUENCES[1]]]),
		RrkCountingLakeTalker.call_step(func(): _show_fish(false)),
		RrkCountingLakeTalker.line_step(RECYCLE_LINE % screen.rng.randi_range(1, RECYCLE_VARIANTS)),
		RrkCountingLakeTalker.play_step(boat, ROW_AWAY_SEQUENCE),
		RrkCountingLakeTalker.call_step(func(): screen.play_sound_name(RECYCLE_SORT_LINE)),
		RrkCountingLakeTalker.play_step(boat, SORT_SEQUENCE),
		RrkCountingLakeTalker.play_step(boat, ROW_BACK_SEQUENCE),
		RrkCountingLakeTalker.call_step(func(): boat.play_sequence(REST_SEQUENCE)),
	]

func _show_fish(shown: bool) -> void:
	for player in fish:
		player.visible = shown

func _award(reward_stage: int, bonus: bool) -> void:
	var session = screen.session()
	if bonus:
		session.award_bonus(screen.path)
		pending_item = screen.ensure_special_item()
		return
	session.award_supply(screen.path)
	pending_item = screen.items[floori(reward_stage / 2.0) - 1]

func _after_bonus(raced: bool) -> void:
	if screen.session().party_due():
		screen.leave_to(CLOSING_SCREEN)
		return
	screen.next_board(raced, true)

func _after_level_end() -> void:
	if screen.session().party_due():
		screen.leave_to(CLOSING_SCREEN)
		return
	owl = screen.load_sheet(RrkAssets.COUNTING_LAKE_OWL, RrkAssets.COUNTING_LAKE_DEPTH_BASE - RrkAssets.COUNTING_LAKE_OWL_LAYER)
	owl.sequence_finished.connect(_on_owl_sequence_finished)
	var sounds = RrkAssets.CAMP_COMMON_BIRD_SOUNDS
	var steps = [
		RrkCountingLakeTalker.play_step(owl, FLY_IN_SEQUENCE),
		RrkCountingLakeTalker.call_step(func(): screen.play_effect(sounds[screen.rng.randi_range(0, sounds.size() - 1)])),
		RrkCountingLakeTalker.play_step(owl, TALK_SEQUENCE),
		RrkCountingLakeTalker.call_step(func(): owl.play_sequence(REST_SEQUENCE)),
	]
	screen.run_steps(steps, _begin_offer)

func _begin_offer() -> void:
	offering = true
	owl_elapsed = 0
	screen.hotspots.add_rect(DECLINE_SPOT, screen.full_screen())
	screen.spot_cursors[DECLINE_SPOT] = RrkAssets.CURSOR_ARROW
	screen.hotspots.add_rect(OWL_SPOT, Rect2i(owl.cel_origin, owl.cel_regions[owl.current_cel].size))

func _close_offer() -> void:
	if not offering:
		return
	offering = false
	screen.hotspots.remove(OWL_SPOT)
	screen.hotspots.remove(DECLINE_SPOT)

func _on_owl_sequence_finished(sequence_name: String) -> void:
	if sequence_name == FLUTTER_SEQUENCE and owl != null and offering:
		owl.play_sequence(REST_SEQUENCE)

func _free_owl() -> void:
	if owl != null:
		screen.free_player(owl)
	owl = null
