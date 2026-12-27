class_name RrkNumberLumberReward
extends RefCounted

const OWL_SPOT = "owl"
const DECLINE_SPOT = "decline"
const OWL_RIDE_SCREEN = "owl_ride"
const CLOSING_SCREEN = "closing"
const NO_REWARD_SEQUENCE = "NoReward"
const REWARD_SEQUENCE = "Reward"
const EXIT_LEVEL_SEQUENCE = "ExitLevel"
const EXIT_PREFIX = "Exit"
const FLY_IN_SEQUENCE = "Flyin"
const OWL_TALK_SEQUENCE = "Talk"
const OWL_IDLE_SEQUENCE = "Idle"
const FLY_AWAY_SEQUENCE = "FlyAway"
const BABS_TALK_SEQUENCE = "Talk"
const BABS_PAUSE_SEQUENCE = "Pause"
const LEVEL_EXIT_VOICE_COUNTER = 3

var screen: RrkNumberLumberScreen = null
var items: RrkAnimationPlayer = null
var special: RrkAnimationPlayer = null
var gopher: RrkAnimationPlayer = null
var owl: RrkAnimationPlayer = null
var cut: RrkNumberLumberCut = null
var bonus = false
var offering = false
var owl_handle = TlcSoundPool.NO_HANDLE
var _awarded = false

func _init(owner_screen: RrkNumberLumberScreen) -> void:
	screen = owner_screen
	cut = RrkNumberLumberCut.new(owner_screen)

func build() -> void:
	items = screen.load_sheet(RrkAssets.NUMBER_LUMBER_ITEMS, RrkAssets.NUMBER_LUMBER_MATTIE_LAYER)
	special = screen.load_sheet(RrkAssets.NUMBER_LUMBER_SPECIAL_ITEM, RrkAssets.NUMBER_LUMBER_GRASS_LAYER)
	special.set_placed_position(RrkAssets.NUMBER_LUMBER_SPECIAL_ITEM_POSITION)

func refresh() -> void:
	var session = screen.session()
	var counter = session.counter(screen.path)
	items.visible = false
	if not session.practice and counter % RrkNumberLumberRules.SUPPLIES_PER_LEVEL != 0:
		show_supply(counter - 1)
	special.visible = not session.practice and session.bonus(screen.path) > 0

func show_supply(frame: int) -> void:
	items.visible = true
	items.set_placed_position(RrkAssets.NUMBER_LUMBER_ITEM_POSITIONS[frame])
	items.show_cel(frame)

func begin() -> void:
	var session = screen.session()
	var step = screen.rules.reward_step(session.counter(screen.path), session.practice)
	var rewarded = step == RrkNumberLumberRules.Reward.SUPPLY
	bonus = rewarded and session.bonus_due(screen.path)
	_awarded = false
	gopher = screen.load_sheet(RrkAssets.NUMBER_LUMBER_GOPHER, RrkAssets.NUMBER_LUMBER_GOPHER_LAYER)
	gopher.sequence_finished.connect(_on_gopher_finished)
	gopher.placement_entered.connect(_on_gopher_placement)
	gopher.play_sequence(REWARD_SEQUENCE if rewarded else NO_REWARD_SEQUENCE)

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
	cut.clear()
	screen.free_player(gopher)
	screen.free_player(owl)
	gopher = null
	owl = null

func _next_board() -> void:
	clear()
	screen.deal_board()

func _on_gopher_placement(sequence_name: String, _index: int) -> void:
	if sequence_name == EXIT_LEVEL_SEQUENCE and gopher.current_cel == RrkAssets.NUMBER_LUMBER_GOPHER_HIDE_CEL:
		items.visible = false
	if _awarded or sequence_name != REWARD_SEQUENCE or gopher.current_cel != RrkAssets.NUMBER_LUMBER_GOPHER_ITEM_CEL:
		return
	_awarded = true
	var session = screen.session()
	if bonus:
		session.award_bonus(screen.path)
		show_supply(RrkAssets.NUMBER_LUMBER_BONUS_FRAME)
		return
	session.award_supply(screen.path)
	show_supply(session.counter(screen.path) - 1)

func _on_gopher_finished(sequence_name: String) -> void:
	if sequence_name == NO_REWARD_SEQUENCE:
		_next_board()
	elif sequence_name == REWARD_SEQUENCE:
		if bonus:
			gopher.visible = false
			cut.begin(_after_cut)
		else:
			_speak_supply()
	elif sequence_name == EXIT_LEVEL_SEQUENCE:
		_finish_level_exit()
	else:
		_next_board()

func _speak_supply() -> void:
	var index = screen.session().counter(screen.path) - 1
	var babs_clip = RrkAssets.NUMBER_LUMBER_REWARD_SOUNDS[RrkAssets.NUMBER_LUMBER_REWARD_ORDER[index]]
	var mattie_clip = RrkAssets.NUMBER_LUMBER_MATTIE_REWARD_SOUNDS[RrkAssets.NUMBER_LUMBER_MATTIE_REWARD_ORDER[index]]
	var segments = [screen.babs_segment(BABS_TALK_SEQUENCE, babs_clip), screen.mattie_segment(mattie_clip)]
	screen.speak(segments, _after_lines)

func _after_lines() -> void:
	var remainder = screen.session().counter(screen.path) % RrkNumberLumberRules.SUPPLIES_PER_LEVEL
	gopher.play_sequence(EXIT_LEVEL_SEQUENCE if remainder == 0 else EXIT_PREFIX + str(remainder))

func _after_cut() -> void:
	screen.talking_babs.player.visible = true
	screen.talking_babs.player.play_sequence(BABS_PAUSE_SEQUENCE)
	gopher.visible = true
	gopher.play_sequence(EXIT_LEVEL_SEQUENCE)

func _finish_level_exit() -> void:
	gopher.visible = false
	if not bonus and screen.session().counter(screen.path) == LEVEL_EXIT_VOICE_COUNTER:
		screen.speak([screen.mattie_segment(RrkAssets.NUMBER_LUMBER_LEVEL_EXIT_SOUND)], _offer_or_close)
	else:
		_offer_or_close()

func _offer_or_close() -> void:
	if screen.session().party_due():
		screen.leave_to(CLOSING_SCREEN)
	elif bonus:
		_next_board()
	else:
		_offer_owl()

func _offer_owl() -> void:
	owl = screen.load_sheet(RrkAssets.NUMBER_LUMBER_OWL, RrkAssets.NUMBER_LUMBER_OWL_LAYER)
	owl.sequence_finished.connect(_on_owl_finished)
	owl.play_sequence(FLY_IN_SEQUENCE)

func _on_owl_finished(sequence_name: String) -> void:
	if sequence_name == FLY_AWAY_SEQUENCE:
		_next_board()
	elif sequence_name == FLY_IN_SEQUENCE:
		owl_handle = screen.play_clip(RrkAssets.CAMP_COMMON_BIRD_SOUNDS[0])
		owl.play_sequence(OWL_TALK_SEQUENCE)
	elif sequence_name == OWL_TALK_SEQUENCE:
		owl.play_sequence(OWL_TALK_SEQUENCE if screen.pool.is_active(owl_handle) else OWL_IDLE_SEQUENCE)
	elif not offering:
		_await_answer()

func _await_answer() -> void:
	offering = true
	owl_handle = TlcSoundPool.NO_HANDLE
	screen.hotspots.add_predicate(DECLINE_SPOT, Rect2i(Vector2i.ZERO, RrkAssets.NATIVE_SIZE), func(point): return not RrkAssets.NUMBER_LUMBER_BACK_REGION.has_point(point))
	screen.spot_cursors[DECLINE_SPOT] = RrkAssets.CURSOR_ARROW
	screen.hotspots.add_rect(OWL_SPOT, Rect2i(owl.cel_origin, owl.cel_regions[owl.current_cel].size))
	screen.set_locked(false)

func _close_offer() -> void:
	offering = false
	screen.hotspots.remove(OWL_SPOT)
	screen.hotspots.remove(DECLINE_SPOT)
