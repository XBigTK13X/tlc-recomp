class_name RrkClosingCamp
extends RefCounted

const LAYER_CHARLIE = 1
const LAYER_MATTIE = 2
const LAYER_FIRE = 3
const LAYER_BACK_ROW = 4
const LAYER_FRONT_ROW = 5
const LAYER_KIDS = [7, 8, 9, 6]
const LAYER_BUTTON = 10
const LAYER_STAR = 11
const REST = "Rest"
const CLICK = "Click"
const BURN = "Burn"
const KID_HOP = ["StartHop", "Hop", "EndHop"]
const HOPS = {
	"reader": ["StartHop", "Hop", "EndHop"],
	"pierre": ["Hop", "Hop", "Hop", "Hop"],
	"babs": ["Hop", "Hop", "Hop", "Hop", "Hop"],
	"baby_bear": ["Hop", "Hop", "Hop", "Hop", "Hop", "EndHop"],
}
const JUMP = ["StartJump", "Jump", "Jump", "Jump", "Jump", "Jump", "Jump", "EndJump"]
const SHOOT = "Shoot"
const STAR_KID = 3
const STAR_PLACEMENT = 3
const TALK_START = "StartTalk"
const TALK_LOOP = "Talk"
const TALK_END = "EndTalk"
const MOVIE_ONE = "Movie1"
const MOVIE_TWO = "Movie2"
const MOVIE_THREE = "Movie3"
const MOVIE_FOUR = "Movie4"
const HOP_EVENT = 1
const KID_COUNT = 4
const SPOT_STOP = "stop"
const SPOT_CHARLIE = "charlie"
const SPOT_KID = "kid_"
const SPOT_FIRE = "fire"
const SOUND_CHARACTERS = ["mattie", "reader", "pierre", "babs", "baby_bear"]
const REPLY_KIDS = [2, 3]

var screen: RrkCampScreen = null
var rules: RrkClosingRules = null
var characters: Dictionary = {}
var kids: Array = []
var fire: RrkAnimationPlayer = null
var star: RrkAnimationPlayer = null
var stop_button: RrkAnimationPlayer = null
var charlie_first: RrkAnimationPlayer = null
var charlie_second: RrkAnimationPlayer = null
var charlie_idle: RrkAnimationPlayer = null
var talkers: Dictionary = {}
var rng = RandomNumberGenerator.new()
var on_ready: Callable = Callable()
var hops_started = 0
var jumps_started = 0
var _chains: Dictionary = {}

func _init(owner_screen: RrkCampScreen, shared_rules: RrkClosingRules) -> void:
	screen = owner_screen
	rules = shared_rules

func build() -> void:
	fire = _place(RrkAssets.CLOSING_FIRE, LAYER_FIRE, BURN)
	characters["mattie"] = _place(RrkAssets.CLOSING_MATTIE[0], LAYER_MATTIE, REST)
	characters["reader"] = _place(RrkAssets.CLOSING_READER, LAYER_BACK_ROW, REST)
	characters["pierre"] = _place(RrkAssets.CLOSING_RACCOON, LAYER_FRONT_ROW, REST)
	characters["babs"] = _place(RrkAssets.CLOSING_BABS[0], LAYER_BACK_ROW, REST)
	characters["baby_bear"] = _place(RrkAssets.CLOSING_BABY_BEAR[0], LAYER_FRONT_ROW, REST)
	for ii in KID_COUNT:
		var kid = _place(RrkAssets.CLOSING_KIDS[ii], LAYER_KIDS[ii], REST)
		kids.append(kid)
		if kid.has_sequence(TALK_START):
			talkers[kid] = RrkCanoeMatchTalker.new(screen, kid)
			talkers[kid].rests_when_idle = false
	kids[STAR_KID].placement_entered.connect(_on_star_kid_placement)
	star = screen.load_sheet(RrkAssets.CLOSING_STAR, LAYER_STAR)
	star.visible = false
	star.sequence_finished.connect(_on_star_finished)
	stop_button = screen.load_sheet(RrkAssets.CLOSING_STOP, LAYER_BUTTON)
	charlie_first = _charlie(RrkAssets.CLOSING_CHARLIE[0])
	charlie_second = _charlie(RrkAssets.CLOSING_CHARLIE[1])
	charlie_idle = screen.load_sheet(RrkAssets.CLOSING_CHARLIE[2], LAYER_CHARLIE)
	charlie_idle.visible = false
	characters["mattie"].sequence_finished.connect(_on_mattie_finished)
	charlie_first.sequence_finished.connect(_on_charlie_first_finished)
	charlie_second.sequence_finished.connect(_on_charlie_second_finished)
	charlie_idle.sequence_finished.connect(_on_charlie_idle_finished)
	charlie_first.screen_event.connect(_on_charlie_event)
	set_visible(false)

func all_players() -> Array:
	var result: Array = [fire, stop_button]
	result.append_array(characters.values())
	result.append_array(kids)
	return result

func set_visible(shown: bool) -> void:
	for player in all_players():
		player.visible = shown

func show_camp() -> void:
	set_visible(true)
	charlie_first.visible = false
	charlie_second.visible = false
	charlie_idle.visible = rules.phase == RrkClosingRules.Phase.FREE
	if charlie_idle.visible:
		charlie_idle.show_cel(0)

func start_intro() -> void:
	rules.phase = RrkClosingRules.Phase.CAMPFIRE_INTRO
	show_camp()
	charlie_first.visible = true
	charlie_first.play_sequence(MOVIE_ONE)
	unlock()

func end_intro() -> void:
	if rules.phase != RrkClosingRules.Phase.CAMPFIRE_INTRO:
		return
	rules.phase = RrkClosingRules.Phase.FREE
	for charlie in [charlie_first, charlie_second]:
		charlie.show_cel(0)
		charlie.visible = false
		screen.pool.stop(charlie.sound_handle)
	screen.pool.stop(characters["mattie"].sound_handle)
	characters["mattie"].play_sequence(REST)
	charlie_idle.visible = true
	charlie_idle.show_cel(0)

func lock() -> void:
	screen.hotspots.clear()

func unlock() -> void:
	screen.hotspots.clear()
	for charlie in [charlie_first, charlie_second, charlie_idle]:
		_add_spot(SPOT_CHARLIE, charlie)
	_add_spot("mattie", characters["mattie"])
	_add_spot(SPOT_FIRE, fire)
	for name in ["babs", "reader", "baby_bear", "pierre"]:
		_add_spot(name, characters[name])
	for number in [4, 1, 2, 3]:
		_add_spot(SPOT_KID + str(number), kids[number - 1])
	_add_spot(SPOT_STOP, stop_button)
	screen.spot_cursors[SPOT_FIRE] = RrkAssets.CURSOR_ARROW
	screen.hotspots.input_locked = false

func on_hotspot(spot_name: String) -> bool:
	if spot_name == SPOT_CHARLIE:
		_replay_charlie()
		return true
	if spot_name.begins_with(SPOT_KID):
		_click_kid(int(spot_name.trim_prefix(SPOT_KID)))
		return true
	return false

func stop_talkers() -> void:
	for talker in talkers.values():
		talker.stop()

func on_sound_finished(handle: int) -> void:
	for talker in talkers.values():
		talker.on_sound_finished(handle)

func hop() -> int:
	var started = 0
	for name in HOPS:
		started += int(_chain(characters[name], HOPS[name]))
	for kid in kids:
		if talkers.has(kid):
			talkers[kid].stop()
		started += int(_chain(kid, KID_HOP))
	return started

func jump() -> int:
	var started = 0
	for name in HOPS:
		started += int(_chain(characters[name], JUMP))
	return started

func hide_everything() -> void:
	set_visible(false)
	star.visible = false
	charlie_first.visible = false
	charlie_second.visible = false
	charlie_idle.visible = false

func _place(sheet_key: String, layer: int, sequence_name: String) -> RrkAnimationPlayer:
	var player = screen.load_sheet(sheet_key, layer)
	player.sequence_finished.connect(_on_finished.bind(player))
	player.play_sequence(sequence_name)
	return player

func _charlie(sheet_key: String) -> RrkAnimationPlayer:
	var player = screen.load_sheet(sheet_key, LAYER_CHARLIE)
	player.visible = false
	return player

func _add_spot(spot_name: String, player: RrkAnimationPlayer) -> void:
	var test = func(point: Vector2i) -> bool: return player.visible and player.current_cel_pixel(Vector2(point))
	screen.hotspots.add_predicate(spot_name, Rect2i(Vector2i.ZERO, RrkAssets.NATIVE_SIZE), test)

func _chain(player: RrkAnimationPlayer, names: Array) -> bool:
	var available: Array = []
	for name in names:
		if player.has_sequence(name):
			available.append(name)
	if available.is_empty():
		return false
	var first = available.pop_front()
	_chains[player] = available
	player.play_sequence(first)
	return true

func _click_kid(number: int) -> void:
	var kid: RrkAnimationPlayer = kids[number - 1]
	_chains.erase(kid)
	if REPLY_KIDS.has(number) and talkers.has(kid):
		var reply = RrkAssets.closing_sound(rules.kid_reply(rng.randi_range(0, RrkClosingRules.KID_REPLY_COUNT - 1)))
		talkers[kid].say([reply], Callable(), TALK_START, TALK_LOOP, TALK_END)
	elif kid.has_sequence(CLICK):
		kid.play_sequence(CLICK)

func _replay_charlie() -> void:
	end_intro()
	screen.pool.stop(charlie_idle.sound_handle)
	charlie_idle.play_sequence(MOVIE_FOUR)

func _on_finished(sequence_name: String, player: RrkAnimationPlayer) -> void:
	var remaining: Array = _chains.get(player, [])
	if not remaining.is_empty():
		var next = remaining.pop_front()
		_chains[player] = remaining
		player.play_sequence(next)
		return
	if talkers.has(player) and talkers[player].active:
		return
	if sequence_name != REST and player.has_sequence(REST):
		player.play_sequence(REST)

func _on_charlie_event(value: int) -> void:
	if value == HOP_EVENT:
		hops_started = hop()

func _on_charlie_first_finished(_sequence_name: String) -> void:
	charlie_first.visible = false
	characters["mattie"].play_sequence(MOVIE_TWO)

func _on_mattie_finished(sequence_name: String) -> void:
	if sequence_name != MOVIE_TWO or rules.phase != RrkClosingRules.Phase.CAMPFIRE_INTRO:
		return
	charlie_second.visible = true
	charlie_second.play_sequence(MOVIE_THREE)

func _on_charlie_second_finished(_sequence_name: String) -> void:
	end_intro()
	jumps_started = jump()
	if on_ready.is_valid():
		on_ready.call()

func _on_charlie_idle_finished(_sequence_name: String) -> void:
	charlie_idle.show_cel(0)
	if charlie_idle.visible:
		jumps_started = jump()

func _on_star_kid_placement(_sequence_name: String, index: int) -> void:
	if index == STAR_PLACEMENT and kids[STAR_KID].visible:
		star.visible = true
		star.play_sequence(SHOOT)

func _on_star_finished(_sequence_name: String) -> void:
	star.visible = false
