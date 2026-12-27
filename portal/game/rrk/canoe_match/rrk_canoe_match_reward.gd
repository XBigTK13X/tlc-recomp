class_name RrkCanoeMatchReward
extends RefCounted

const Kind = RrkCanoeMatchRules.Kind

const OWL_SPOT = "owl"
const DECLINE_SPOT = "decline"
const OWL_RIDE_SCREEN = "owl_ride"
const CLOSING_SCREEN = "closing"
const NO_REWARD_SEQUENCE = "NoReward"
const REWARD_SEQUENCE = "Reward"
const EXIT_LEVEL_SEQUENCE = "ExitLevel"
const EXIT_PREFIX = "Exit"
const BONUS_ITEM = "ItemExtra"
const FLY_IN_SEQUENCE = "FlyIn"
const FLY_AWAY_SEQUENCE = "FlyAway"
const IDLE_SEQUENCE = "Idle"
const SPIKE_START_SEQUENCE = "StartTalk"
const SPIKE_END_SEQUENCE = "EndTalk"
const SPIKE_PREFIX = "Found"
const SPIKE_PICTURES = [1, 2, 3, 2, 4]
const LEVEL_EXIT_VOICE_COUNTER = 3

var screen: RrkCanoeMatchScreen = null
var gopher: RrkAnimationPlayer = null
var exits: RrkAnimationPlayer = null
var owl: RrkAnimationPlayer = null
var mouth: RrkAnimationPlayer = null
var spike: RrkAnimationPlayer = null
var offering = false
var owl_elapsed = 0
var owl_waiting = false
var _kind = Kind.NONE
var owl_handle = TlcSoundPool.NO_HANDLE
var _exit_waits = 0

func _init(owner_screen: RrkCanoeMatchScreen) -> void:
	screen = owner_screen

func begin() -> void:
	var session = screen.session()
	screen.cards.hide_pictures(range(RrkCanoeMatchRules.CARD_COUNT))
	_kind = screen.rules.reward_step(session.counter(screen.path), session.bonus(screen.path) > 0, session.practice)
	if _kind == Kind.BONUS:
		session.award_bonus(screen.path)
		if session.party_due():
			screen.leave_to(CLOSING_SCREEN)
			return
	elif _kind == Kind.SUPPLY:
		session.award_supply(screen.path)
	gopher = _load(RrkAssets.CANOE_MATCH_GOPHER, RrkAssets.CANOE_MATCH_REWARD_LAYER)
	gopher.sequence_finished.connect(_on_gopher_finished)
	gopher.placement_entered.connect(_on_gopher_placement)
	gopher.play_sequence(NO_REWARD_SEQUENCE if _kind == Kind.NONE else REWARD_SEQUENCE)

func on_tick() -> void:
	if not owl_waiting:
		return
	owl_elapsed += TlcSequence.MILLISECONDS_PER_TICK
	if owl_elapsed >= RrkAssets.CANOE_MATCH_OWL_MILLISECONDS:
		decline()

func on_sound_finished(finished_handle: int) -> void:
	if finished_handle != owl_handle:
		return
	owl_handle = TlcSoundPool.NO_HANDLE
	owl.play_sequence(IDLE_SEQUENCE)
	_await_answer()

func accept() -> void:
	_close_offer()
	screen.leave_to(OWL_RIDE_SCREEN, screen.path)

func decline() -> void:
	_close_offer()
	screen.set_locked(true)
	owl.play_sequence(FLY_AWAY_SEQUENCE)

func _load(sheet_key: String, layer: int) -> RrkAnimationPlayer:
	return screen.load_sheet(sheet_key, layer)

func _free(player: RrkAnimationPlayer) -> void:
	if player == null:
		return
	screen.players.erase(player)
	player.get_parent().remove_child(player)
	player.queue_free()

func _next_round() -> void:
	for player in [gopher, exits, owl, mouth, spike]:
		_free(player)
	gopher = null
	exits = null
	owl = null
	mouth = null
	spike = null
	screen.new_round()

func _on_gopher_placement(sequence_name: String, index: int) -> void:
	if sequence_name != REWARD_SEQUENCE or index != RrkAssets.CANOE_MATCH_GOPHER_ITEM_FRAME:
		return
	var item = BONUS_ITEM if _kind == Kind.BONUS else RrkCanoeMatchScreen.ITEM_PREFIX + str(screen.session().counter(screen.path))
	screen.show_supply(item)

func _on_gopher_finished(sequence_name: String) -> void:
	if sequence_name == EXIT_LEVEL_SEQUENCE:
		_finish_level_exit()
	elif sequence_name == NO_REWARD_SEQUENCE:
		_next_round()
	elif _kind == Kind.BONUS:
		gopher.visible = false
		_show_mouth()
	else:
		screen.speak_lines(_supply_lines(), _after_lines)

func _supply_lines() -> Array:
	var counter = screen.session().counter(screen.path)
	if counter == 1:
		var reader = RrkAssets.CANOE_MATCH_SUPPLY_FIRST_READER_SOUNDS
		var mattie = RrkAssets.CANOE_MATCH_SUPPLY_FIRST_MATTIE_SOUNDS
		return [reader[0], mattie[0], reader[1], mattie[1], reader[2]]
	return [RrkAssets.CANOE_MATCH_SUPPLY_READER_SOUNDS[counter - 2], RrkAssets.CANOE_MATCH_SUPPLY_MATTIE_SOUNDS[counter - 2]]

func _after_lines() -> void:
	var counter = screen.session().counter(screen.path)
	if counter % RrkCanoeMatchScreen.SUPPLIES_PER_PICTURE_SET != 0:
		gopher.visible = false
		var choice = screen.rng.randi_range(0, RrkAssets.CANOE_MATCH_GOPHER_EXITS.size() - 1)
		exits = _load(RrkAssets.CANOE_MATCH_GOPHER_EXITS[choice], RrkAssets.CANOE_MATCH_REWARD_LAYER)
		exits.sequence_finished.connect(func(_name): _next_round())
		exits.play_sequence(EXIT_PREFIX + str(choice + 1))
		return
	_exit_waits = 2 if counter == LEVEL_EXIT_VOICE_COUNTER else 1
	gopher.play_sequence(EXIT_LEVEL_SEQUENCE)
	if counter == LEVEL_EXIT_VOICE_COUNTER:
		screen.mattie.say([RrkAssets.CANOE_MATCH_LEVEL_EXIT_SOUND], _finish_level_exit)

func _finish_level_exit() -> void:
	_exit_waits -= 1
	if _exit_waits > 0:
		return
	gopher.visible = false
	if screen.session().party_due():
		screen.leave_to(CLOSING_SCREEN)
		return
	owl = _load(RrkAssets.CANOE_MATCH_OWL, RrkAssets.CANOE_MATCH_REWARD_LAYER)
	owl.sequence_finished.connect(_on_owl_finished)
	owl.play_sequence(FLY_IN_SEQUENCE)

func _on_owl_finished(sequence_name: String) -> void:
	if sequence_name == FLY_AWAY_SEQUENCE:
		_next_round()
	elif sequence_name == FLY_IN_SEQUENCE:
		var sounds = RrkAssets.CAMP_COMMON_BIRD_SOUNDS
		owl_handle = screen.play_clip(sounds[screen.rng.randi_range(0, sounds.size() - 1)])
		owl.play_sequence(RrkCanoeMatchTalker.TALK)
		if not screen.pool.is_active(owl_handle):
			on_sound_finished(owl_handle)
	elif sequence_name == RrkCanoeMatchTalker.TALK and owl_handle != TlcSoundPool.NO_HANDLE:
		owl.play_sequence(RrkCanoeMatchTalker.TALK)

func _await_answer() -> void:
	offering = true
	owl_waiting = true
	owl_elapsed = 0
	screen.hotspots.add_rect(DECLINE_SPOT, Rect2i(Vector2i.ZERO, RrkAssets.NATIVE_SIZE))
	screen.spot_cursors[DECLINE_SPOT] = RrkAssets.CURSOR_ARROW
	screen.hotspots.add_rect(OWL_SPOT, Rect2i(owl.cel_origin, owl.cel_regions[owl.current_cel].size))
	screen.hotspots.unbind_key(KEY_ESCAPE)
	screen.hotspots.input_locked = false

func _close_offer() -> void:
	offering = false
	owl_waiting = false
	screen.hotspots.remove(OWL_SPOT)
	screen.hotspots.remove(DECLINE_SPOT)
	screen.hotspots.bind_key(KEY_ESCAPE, RrkCanoeMatchScreen.BACK_SPOT)

func _show_mouth() -> void:
	screen.cover_scene(RrkAssets.CANOE_MATCH_REWARD_BACKGROUND, RrkAssets.CANOE_MATCH_REWARD_BACKGROUND)
	mouth = _load(RrkAssets.CANOE_MATCH_MOUTH, RrkAssets.CANOE_MATCH_REWARD_LAYER)
	mouth.sequence_finished.connect(func(_name): _show_spike())
	mouth.play_sequence(REWARD_SEQUENCE)

func _show_spike() -> void:
	mouth.visible = false
	screen.show_scene(RrkAssets.CAMP_COMMON_PALETTE, RrkAssets.CAMP_COMMON_BACKGROUND)
	spike = _load(RrkAssets.CAMP_COMMON_SPIKE_SHEET, RrkAssets.CANOE_MATCH_REWARD_LAYER)
	spike.sequence_finished.connect(_on_spike_finished)
	spike.play_sequence(SPIKE_START_SEQUENCE)

func _found_sequence() -> String:
	var owned = 0
	for path_number in range(1, RrkAssets.PATH_COUNT + 1):
		if screen.session().bonus(path_number) > 0:
			owned += 1
	return SPIKE_PREFIX + str(SPIKE_PICTURES[clampi(owned, 1, SPIKE_PICTURES.size()) - 1])

func _on_spike_finished(sequence_name: String) -> void:
	if sequence_name == SPIKE_START_SEQUENCE:
		spike.play_sequence(_found_sequence())
	elif sequence_name == SPIKE_END_SEQUENCE:
		screen.uncover_scene()
		_next_round()
	else:
		spike.play_sequence(SPIKE_END_SEQUENCE)
