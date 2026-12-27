class_name RrkGetYourBearingsReward
extends RefCounted

const OWL_SPOT = "owl"
const DECLINE_SPOT = "decline"
const DECLINE_REGION = Rect2i(0, 0, 640, 460)
const OWL_RIDE_SCREEN = "owl_ride"
const CLOSING_SCREEN = "closing"
const NO_REWARD_SEQUENCE = "NoRward"
const REWARD_SEQUENCE = "Reward"
const EXIT_LEVEL_SEQUENCE = "ExitLevel"
const FLY_IN_SEQUENCE = "Flyin"
const OWL_TALK_SEQUENCE = "Talk"
const OWL_IDLE_SEQUENCE = "Idle"
const FLY_AWAY_SEQUENCE = "FlyAway"
const CLOCK_RING_LONG = "Alarm"
const PAPA_ALARM = "Alarm"
const PAPA_BLINK = "Blink"
const PICTURE_CEL_EVENT = 23
const PICTURE_HIDE_CEL = 35
const FINDS_PER_REWARD = 2
const REWARD_LINES = {
	1: ["P01", "B27", "P02", "M18", "B28", "M02", "Exit1", "Yawn2", "B29"],
	2: ["P03", "B30", "P04", "M03", "Exit2", "Yawn2", "B31"],
	3: ["P05", "M04", "B32", "M05", "ExitLevel", "M06"],
	4: ["P06", "Exit3", "Yawn2", "B36"],
	5: ["P07", "M07", "Exit2", "Yawn2", "B38"],
	6: ["P08", "B37", "M08", "ExitLevel"],
	7: ["P09", "M09", "Exit1", "Yawn2", "B38"],
	8: ["P10", "B43", "Exit3", "Yawn2", "B38"],
	9: ["P11", "B45", "M10", "B46", "ExitLevel"],
	10: ["M11", "P12", "Exit1", "Yawn2", "B44"],
	11: ["M12", "P13", "Exit3", "Yawn2", "B38"],
	12: ["M13", "B52A", "P14", "M14", "B53", "ExitLevel"],
}

var screen: RrkGetYourBearingsScreen = null
var picture: RrkAnimationPlayer = null
var gopher: RrkAnimationPlayer = null
var owl: RrkAnimationPlayer = null
var cut: RrkGetYourBearingsCut = null
var finds = 0
var bonus = false
var offering = false
var owl_handle = TlcSoundPool.NO_HANDLE

func _init(owner_screen: RrkGetYourBearingsScreen) -> void:
	screen = owner_screen
	cut = RrkGetYourBearingsCut.new(owner_screen)

func build() -> void:
	picture = screen.load_sheet(RrkAssets.GET_YOUR_BEARINGS_PICTURES, RrkAssets.GET_YOUR_BEARINGS_PICTURE_LAYER)
	picture.visible = false
	var session = screen.session()
	var resting = RrkGetYourBearingsRules.resting_cel(session.counter(screen.path))
	if not session.practice and resting >= 0:
		show_picture(resting)
	gopher = screen.load_sheet(RrkAssets.GET_YOUR_BEARINGS_GOPHER, RrkAssets.GET_YOUR_BEARINGS_GOPHER_LAYER)
	gopher.stop()
	gopher.placement_entered.connect(_on_gopher_placement)
	screen.talker.watch(gopher)

func show_picture(cel: int) -> void:
	picture.visible = true
	picture.set_placed_position(RrkGetYourBearingsRules.picture_point(cel))
	picture.show_cel(cel)

func find() -> void:
	var session = screen.session()
	if session.practice:
		screen.talker.say([_clock_line(CLOCK_RING_LONG), _papa_line("17"), _sequence_line(screen.papa, screen.YAWN)], screen.new_round)
		return
	finds += 1
	if screen.complete or finds % FINDS_PER_REWARD != 0:
		_miss_reward()
	else:
		_award()

func offer() -> void:
	screen.set_locked(true)
	owl = screen.load_sheet(RrkAssets.GET_YOUR_BEARINGS_OWL, RrkAssets.GET_YOUR_BEARINGS_OWL_LAYER)
	owl.sequence_finished.connect(_on_owl_finished)
	owl.play_sequence(FLY_IN_SEQUENCE)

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
	owl_handle = TlcSoundPool.NO_HANDLE
	cut.clear()
	for player in [picture, gopher, owl]:
		screen.free_player(player)
	picture = null
	gopher = null
	owl = null

func _miss_reward() -> void:
	var lines = [_clock_line(screen.CLOCK_RING)]
	lines.append(_papa_line("17") if screen.complete else _sequence_line(screen.papa, screen.YAWN))
	lines.append(_sequence_line(gopher, NO_REWARD_SEQUENCE))
	if not screen.complete:
		lines.append(_baby_line("29"))
	screen.talker.say(lines, screen.new_round)

func _award() -> void:
	var session = screen.session()
	bonus = session.bonus_due(screen.path)
	if bonus:
		session.award_bonus(screen.path)
	else:
		session.award_supply(screen.path)
	screen.complete = session.counter(screen.path) >= RrkGetYourBearingsRules.FULL_COUNTER
	screen.board.clock.play_sequence(CLOCK_RING_LONG)
	var lines = [
		RrkGetYourBearingsTalker.line(screen.papa, PAPA_ALARM, RrkAssets.GET_YOUR_BEARINGS_CLOCK_SOUND, screen.AWAKE),
		_sequence_line(screen.papa, screen.AWAKE),
		_sequence_line(screen.papa, PAPA_BLINK),
		_sequence_line(gopher, REWARD_SEQUENCE),
	]
	if bonus:
		screen.talker.say(lines, _begin_cut)
		return
	for token in REWARD_LINES[session.counter(screen.path)]:
		lines.append(_token_line(token))
	screen.talker.say(lines, _after_reward)

func _begin_cut() -> void:
	screen.set_locked(true)
	cut.begin(_after_cut)

func _after_cut() -> void:
	screen.special_item.visible = true
	screen.talker.say([_sequence_line(gopher, EXIT_LEVEL_SEQUENCE), _sequence_line(screen.papa, screen.YAWN)], screen.new_round)

func _after_reward() -> void:
	var session = screen.session()
	var counter = session.counter(screen.path)
	if counter >= RrkGetYourBearingsRules.FULL_COUNTER and session.party_due():
		screen.leave_to(CLOSING_SCREEN)
	elif counter % RrkGetYourBearingsRules.COUNTERS_PER_LEVEL == 0:
		offer()
	else:
		screen.new_round()

func _token_line(token: String) -> Dictionary:
	match token.left(1):
		"P":
			return _papa_line(token.substr(1))
		"B":
			return _baby_line(token.substr(1))
		"M":
			return RrkGetYourBearingsTalker.line(screen.mattie, screen.MATTIE_TALK, RrkAssets.GET_YOUR_BEARINGS_MATTIE_SOUNDS[token.substr(1)], screen.REST, screen.MATTIE_START)
		"Y":
			return _sequence_line(screen.papa, token)
	return _sequence_line(gopher, token)

func _sequence_line(player: RrkAnimationPlayer, sequence_name: String) -> Dictionary:
	return RrkGetYourBearingsTalker.line(player, sequence_name)

func _clock_line(ring: String) -> Dictionary:
	return RrkGetYourBearingsTalker.line(screen.board.clock, ring, RrkAssets.GET_YOUR_BEARINGS_CLOCK_SOUND, screen.CLOCK_STILL)

func _papa_line(line_id: String) -> Dictionary:
	return RrkGetYourBearingsTalker.line(screen.papa, screen.PAPA_TALK, RrkAssets.GET_YOUR_BEARINGS_PAPA_SOUNDS[line_id], screen.AWAKE)

func _baby_line(line_id: String) -> Dictionary:
	return RrkGetYourBearingsTalker.line(screen.baby, screen.NEUTRAL_TALK, RrkAssets.GET_YOUR_BEARINGS_BABY_SOUNDS[line_id], screen.REST)

func _on_gopher_placement(sequence_name: String, _index: int) -> void:
	if sequence_name == REWARD_SEQUENCE and gopher.current_cel == PICTURE_CEL_EVENT:
		show_picture(RrkGetYourBearingsRules.reward_cel(screen.session().counter(screen.path), bonus))
	elif sequence_name == EXIT_LEVEL_SEQUENCE and gopher.current_cel == PICTURE_HIDE_CEL:
		picture.visible = false

func _on_owl_finished(sequence_name: String) -> void:
	if sequence_name == FLY_AWAY_SEQUENCE:
		_after_decline()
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
	screen.hotspots.add_rect(DECLINE_SPOT, DECLINE_REGION)
	screen.spot_cursors[DECLINE_SPOT] = RrkAssets.CURSOR_ARROW
	screen.hotspots.add_rect(OWL_SPOT, Rect2i(owl.cel_origin, owl.cel_regions[owl.current_cel].size))
	screen.set_locked(false)

func _close_offer() -> void:
	offering = false
	screen.hotspots.remove(OWL_SPOT)
	screen.hotspots.remove(DECLINE_SPOT)

func _after_decline() -> void:
	screen.free_player(owl)
	owl = null
	if screen.complete:
		screen.talker.say([RrkGetYourBearingsTalker.line(screen.mattie, screen.MATTIE_TALK, RrkAssets.GET_YOUR_BEARINGS_MATTIE_COMPLETE_SOUND, screen.REST, screen.MATTIE_START)], screen.new_round)
		return
	screen.session().mark_intro_played(screen.path)
	screen.new_round([_sequence_line(screen.papa, screen.YAWN), _baby_line("33")], true)
