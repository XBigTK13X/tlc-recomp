class_name RrkDinerLineupReward
extends RefCounted

const OWL_SPOT = "owl"
const DECLINE_SPOT = "decline"
const OWL_RIDE_SCREEN = "owl_ride"
const CLOSING_SCREEN = "closing"
const CUT_SCREEN = "site_cut"
const NO_REWARD_SEQUENCE = "NoReward"
const REWARD_SEQUENCE = "Reward"
const EXIT_LEVEL_SEQUENCE = "ExitLevel"
const EXIT_SEQUENCE = "DefSeq"
const FLY_IN_SEQUENCE = "FlyIn"
const TALK_SEQUENCE = "Talk"
const END_TALK_SEQUENCE = "EndTalk"
const FLY_AWAY_SEQUENCE = "FlyAway"
const BANJO_CEL = 12
const LINE_SPEAKERS = ["pierre", "mattie", "pierre_again"]

var screen: RrkDinerLineupScreen = null
var gopher: RrkAnimationPlayer = null
var exits: RrkAnimationPlayer = null
var owl: RrkAnimationPlayer = null
var bonus = false
var offering = false
var owl_elapsed = 0
var owl_handle = TlcSoundPool.NO_HANDLE

func _init(owner_screen: RrkDinerLineupScreen) -> void:
	screen = owner_screen

func begin() -> void:
	var session = screen.session()
	var step = screen.rules.reward_step(session.counter(screen.path), session.practice)
	var rewarded = step == RrkDinerLineupRules.Reward.REWARD
	bonus = rewarded and session.bonus_due(screen.path)
	gopher = _load(RrkAssets.DINER_LINEUP_GOPHER, RrkAssets.DINER_LINEUP_GOPHER_EXIT_LAYER)
	gopher.sequence_finished.connect(_on_gopher_finished)
	gopher.placement_entered.connect(_on_gopher_placement)
	gopher.play_sequence(REWARD_SEQUENCE if rewarded else NO_REWARD_SEQUENCE)

func on_tick() -> void:
	if not offering:
		return
	owl_elapsed += TlcSequence.MILLISECONDS_PER_TICK
	if owl_elapsed >= RrkAssets.DINER_LINEUP_OWL_MILLISECONDS:
		decline()

func on_sound_finished(finished_handle: int) -> void:
	if finished_handle != owl_handle:
		return
	owl_handle = TlcSoundPool.NO_HANDLE
	if owl.sequence_name == TALK_SEQUENCE:
		owl.play_sequence(END_TALK_SEQUENCE)

func accept() -> void:
	_close_offer()
	screen.leave_to(OWL_RIDE_SCREEN, screen.path)

func decline() -> void:
	_close_offer()
	screen.set_locked(true)
	owl.play_sequence(FLY_AWAY_SEQUENCE)

func clear() -> void:
	if offering:
		_close_offer()
	var stopped = owl_handle
	owl_handle = TlcSoundPool.NO_HANDLE
	if stopped != TlcSoundPool.NO_HANDLE:
		screen.pool.stop(stopped)
	for player in [gopher, exits, owl]:
		_free(player)
	gopher = null
	exits = null
	owl = null

func _load(sheet_key: String, layer: int) -> RrkAnimationPlayer:
	return screen.load_sheet(sheet_key, layer)

func _free(player: RrkAnimationPlayer) -> void:
	if player == null:
		return
	screen.players.erase(player)
	player.get_parent().remove_child(player)
	player.queue_free()

func _on_gopher_placement(sequence_name: String, index: int) -> void:
	if sequence_name == EXIT_LEVEL_SEQUENCE and index == RrkAssets.DINER_LINEUP_GOPHER_HIDE_FRAME:
		screen.supplies.visible = false
	if sequence_name != REWARD_SEQUENCE or index != RrkAssets.DINER_LINEUP_GOPHER_ITEM_FRAME:
		return
	if bonus:
		screen.show_supply(BANJO_CEL)
		return
	screen.session().award_supply(screen.path)
	screen.show_supply(screen.session().counter(screen.path) - 1)

func _on_gopher_finished(sequence_name: String) -> void:
	if sequence_name == EXIT_LEVEL_SEQUENCE:
		_finish_level_exit()
	elif sequence_name == NO_REWARD_SEQUENCE:
		screen.new_round()
	elif bonus:
		screen.session().award_bonus(screen.path)
		screen.leave_to(CUT_SCREEN, screen.path)
	else:
		screen.queue.start(_supply_segments(), _after_lines)

func _supply_segments() -> Array:
	var row: Dictionary = screen.board.table["reward_lines"][screen.session().counter(screen.path) - 1]
	var segments: Array = []
	for speaker in LINE_SPEAKERS:
		var number = int(row[speaker])
		if number == 0:
			continue
		var talker = screen.mattie if speaker == "mattie" else screen.pierre
		var clip = RrkAssets.key(RrkAssets.DINER_LINEUP_LIBRARY, number)
		segments.append(RrkDinerLineupQueue.segment(talker, talker.line_steps([clip])))
	return segments

func _after_lines() -> void:
	var counter = screen.session().counter(screen.path)
	if counter % RrkDinerLineupRules.SUPPLIES_PER_LEVEL != 0:
		gopher.visible = false
		exits = _load(RrkAssets.DINER_LINEUP_GOPHER_EXITS[screen.board.dealt.gopher_exit], RrkAssets.DINER_LINEUP_GOPHER_EXIT_LAYER)
		exits.sequence_finished.connect(func(_name): screen.new_round())
		exits.play_sequence(EXIT_SEQUENCE)
		return
	gopher.z_index = screen.layer_base + RrkAssets.DINER_LINEUP_GOPHER_LAYER
	gopher.play_sequence(EXIT_LEVEL_SEQUENCE)

func _finish_level_exit() -> void:
	gopher.visible = false
	if not screen.started_low:
		_offer_ride()
		return
	screen.started_low = false
	var mattie = screen.mattie
	var steps = mattie.line_steps([RrkAssets.DINER_LINEUP_MATTIE_EXIT_SOUND])
	screen.queue.start([RrkDinerLineupQueue.segment(mattie, steps)], _offer_ride)

func _offer_ride() -> void:
	if screen.session().party_due():
		screen.leave_to(CLOSING_SCREEN)
		return
	owl = _load(RrkAssets.DINER_LINEUP_OWL, RrkAssets.DINER_LINEUP_OWL_LAYER)
	owl.sequence_finished.connect(_on_owl_finished)
	owl.play_sequence(FLY_IN_SEQUENCE)

func _on_owl_finished(sequence_name: String) -> void:
	if sequence_name == FLY_AWAY_SEQUENCE:
		screen.new_round()
	elif sequence_name == END_TALK_SEQUENCE:
		_await_answer()
	elif sequence_name in [FLY_IN_SEQUENCE, TALK_SEQUENCE]:
		if sequence_name == FLY_IN_SEQUENCE:
			owl_handle = screen.play_clip(RrkAssets.DINER_LINEUP_OWL_SOUNDS[screen.board.dealt.voice])
		var talking = screen.pool.is_active(owl_handle)
		owl.play_sequence(TALK_SEQUENCE if talking else END_TALK_SEQUENCE)

func _await_answer() -> void:
	offering = true
	owl_elapsed = 0
	screen.hotspots.add_rect(DECLINE_SPOT, Rect2i(Vector2i.ZERO, RrkAssets.NATIVE_SIZE))
	screen.spot_cursors[DECLINE_SPOT] = RrkAssets.CURSOR_ARROW
	screen.hotspots.add_rect(OWL_SPOT, Rect2i(owl.cel_origin, owl.cel_regions[owl.current_cel].size))
	screen.hotspots.unbind_key(KEY_ESCAPE)
	screen.hotspots.input_locked = false

func _close_offer() -> void:
	offering = false
	screen.hotspots.remove(OWL_SPOT)
	screen.hotspots.remove(DECLINE_SPOT)
	screen.hotspots.bind_key(KEY_ESCAPE, RrkDinerLineupScreen.BACK_SPOT)
