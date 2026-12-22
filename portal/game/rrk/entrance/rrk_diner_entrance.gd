class_name RrkDinerEntrance
extends RrkEntrancePath

const MATTIE_SPOT = "mattie"
const PIERRE_SPOT = "pierre"
const VISITED_INDEX = 4
const IDLE_TICKS = 150
const IDLE_HOST = 5
const IDLE_MATTIE = 6
const IDLE_PIERRE = 7
const IDLE_TAIL = 8
const CUTS = [
	[RrkAssets.P2_ENTRANCE_PIERRE_CUT, RrkAssets.P2_ENTRANCE_PIERRE_CUT_SOUND, RrkAssets.P2_ENTRANCE_CUT_ONE_BACKGROUND],
	[RrkAssets.P2_ENTRANCE_MAT_CUT, RrkAssets.P2_ENTRANCE_MAT_CUT_SOUND, RrkAssets.P2_ENTRANCE_CUT_TWO_BACKGROUND],
]

var mattie: RrkAnimationPlayer = null
var mattie_leaves: RrkAnimationPlayer = null
var greeter: RrkAnimationPlayer = null
var pierre: RrkAnimationPlayer = null
var walker: RrkAnimationPlayer = null
var site_exit: RrkAnimationPlayer = null
var idle_pierre: RrkAnimationPlayer = null
var cuts: Array = []
var talkers: Dictionary = {}

func background() -> String:
	return RrkAssets.P2_ENTRANCE_MAIN_BACKGROUND

func music() -> String:
	return RrkAssets.P2_ENTRANCE_MUSIC_SOUND

func lenny_sheet() -> String:
	return RrkAssets.P2_ENTRANCE_LENNY

func lenny_rest() -> String:
	return "Blink"

func clock_sheet() -> String:
	return RrkAssets.P2_ENTRANCE_SCREEN

func clock_sequence() -> String:
	return "Screen"

func clock_line() -> String:
	return RrkAssets.P2_ENTRANCE_MAT_SCREEN_SOUND

func clock_layer() -> int:
	return RrkAssets.P2_ENTRANCE_SCREEN_LAYER

func default_layer() -> int:
	return RrkAssets.P2_ENTRANCE_DEFAULT_LAYER

func prop_table() -> Array:
	return RrkAssets.P2_ENTRANCE_PROPS

func props_restart() -> bool:
	return false

func story_follows_walk() -> bool:
	return false

func campsite_region() -> Rect2i:
	return RrkAssets.P2_ENTRANCE_CAMPSITE_REGION

func site_region() -> Rect2i:
	return RrkAssets.P2_ENTRANCE_SITE_REGION

func visited_index() -> int:
	return VISITED_INDEX

func idle_ticks() -> int:
	return IDLE_TICKS

func build() -> void:
	mattie = _hidden(RrkAssets.P2_ENTRANCE_MAT, RrkAssets.P2_ENTRANCE_MAT_LAYER)
	mattie_leaves = _hidden(RrkAssets.P2_ENTRANCE_MAT_LEAVES, RrkAssets.P2_ENTRANCE_MAT_LAYER)
	greeter = _hidden(RrkAssets.P2_ENTRANCE_PIERRE_GREETS, RrkAssets.P2_ENTRANCE_PIERRE_LAYER)
	pierre = _hidden(RrkAssets.P2_ENTRANCE_PIERRE, RrkAssets.P2_ENTRANCE_PIERRE_LAYER)
	walker = _hidden(RrkAssets.P2_ENTRANCE_PIERRE_WALKS_OFF, RrkAssets.P2_ENTRANCE_PIERRE_LAYER)
	site_exit = _hidden(RrkAssets.P2_ENTRANCE_PIERRE_SITE_EXIT, RrkAssets.P2_ENTRANCE_PIERRE_LAYER)
	idle_pierre = _hidden(RrkAssets.P2_ENTRANCE_PIERRE_IDLE, RrkAssets.P2_ENTRANCE_PIERRE_LAYER)
	for cut in CUTS:
		cuts.append(_hidden(cut[0], default_layer()))
	talkers = {
		"mattie_near": _talker(mattie, "Talk", "Rest"),
		"mattie_far": _talker(mattie, "Talk2", "Rest2"),
		"mattie_bye": _talker(mattie_leaves, "Bye", ""),
		"greeting_one": _talker(greeter, "Seq1", ""),
		"greeting_two": _talker(greeter, "Seq2", ""),
		"pierre": _talker(pierre, "Seq2", "Seq3"),
		"cut_one": _talker(cuts[0], "", ""),
		"cut_two": _talker(cuts[1], "", ""),
	}
	mattie.sequence_finished.connect(_on_mattie_finished)
	idle_pierre.sequence_finished.connect(_on_idle_pierre_finished)
	_add_over_spot(MATTIE_SPOT, mattie)
	_add_over_spot(PIERRE_SPOT, pierre)
	var screen_rect = screen.hotspots.spot_rect(RrkEntranceProps.CLOCK_SPOT)
	screen.hotspots.remove(RrkEntranceProps.CLOCK_SPOT)
	screen.hotspots.add_rect(RrkEntranceProps.CLOCK_SPOT, screen_rect)

func arrive_from_gateway() -> void:
	var first_visit = not screen.session().visited(VISITED_INDEX)
	screen.host_present = RrkDinerEntranceRules.host_present(screen.arrival, first_visit, screen.host_present)
	if first_visit:
		_queue_first_visit()
		return
	_stand(pierre, "Seq3")
	screen.queue.together([[mattie, ["EnterFrom2B"]], [pierre, ["Seq1"]]])
	screen.queue.together([], [[talkers.pierre, RrkAssets.P2_ENTRANCE_PIERRE_WELCOME_SOUND]])

func arrive_from_site() -> void:
	screen.host_present = false
	screen.queue.play(mattie, ["EnterFrom2D", "Rest2"])

func arrive_from_learn() -> void:
	mattie.visible = true
	mattie.play_sequence("Rest" if _on_gateway_side() else "Rest2")
	if screen.host_present:
		_stand(pierre, "Seq3")

func stop_cast() -> void:
	_stop_talkers()
	for player in [mattie, mattie_leaves, greeter, pierre, walker, site_exit, idle_pierre] + cuts:
		if player.playing:
			player.show_cel(player.current_cel)
	for player in [mattie_leaves, greeter, walker, site_exit, idle_pierre] + cuts:
		player.visible = false
	mattie.visible = true
	if screen.host_present:
		_stand(pierre, "Seq3")

func leave(exit: RrkEntranceRules.Exit) -> void:
	var steps = RrkDinerEntranceRules.exit_steps(screen.arrival, exit, screen.host_present)
	if exit == RrkEntranceRules.Exit.CAMPSITE:
		_leave_for_campsite(steps)
		return
	var chains: Array = [[mattie, [steps.back()]]]
	if steps.size() > 1:
		pierre.visible = false
		chains.append([site_exit, [steps.front()]])
	var talks: Array = []
	if RrkDinerEntranceRules.checks_story(screen.arrival, exit):
		talks = screen.story_talks()
	screen.queue.together(chains, talks)

func click(spot_name: String) -> void:
	if spot_name == MATTIE_SPOT:
		click_mattie()
	elif spot_name == PIERRE_SPOT:
		click_pierre()

func click_mattie() -> void:
	if _is_mattie_busy():
		return
	_flush()
	var talker: RrkEntranceTalker = talkers.mattie_near if _on_gateway_side() else talkers.mattie_far
	talker.say(RrkDinerEntranceRules.mattie_click_clip(screen.arrival, screen.session().counter(screen.path)))

func click_pierre() -> void:
	if not screen.host_present or _is_pierre_busy():
		return
	_flush()
	talkers.pierre.say(RrkAssets.P2_ENTRANCE_PIERRE_CLICK_SOUND)

func idle(value: int) -> void:
	if value < RrkAssets.P2_ENTRANCE_IDLE_PROPS.size():
		screen.props.press(RrkAssets.P2_ENTRANCE_IDLE_PROPS[value])
		return
	match value:
		IDLE_HOST:
			if screen.host_present and not _is_pierre_busy():
				pierre.visible = false
				idle_pierre.visible = true
				idle_pierre.play_sequence("DefSeq")
		IDLE_MATTIE:
			click_mattie()
		IDLE_PIERRE:
			click_pierre()
		IDLE_TAIL:
			if _on_gateway_side() and not _is_mattie_busy():
				mattie.play_sequence("Tail")

func is_talking() -> bool:
	return talkers.values().any(func(talker): return talker.active)

func on_sound_finished(finished_handle: int) -> void:
	for talker in talkers.values():
		talker.on_sound_finished(finished_handle)

func remember() -> void:
	screen.session().mark_visited(VISITED_INDEX)

func _queue_first_visit() -> void:
	_stand(greeter, "Seq1")
	screen.queue.together([[mattie, ["EnterFrom2B"]]], [[talkers.greeting_one, RrkAssets.P2_ENTRANCE_PIERRE_GREETING_ONE_SOUND]])
	screen.queue.together([], [[talkers.greeting_two, RrkAssets.P2_ENTRANCE_PIERRE_GREETING_TWO_SOUND]])
	screen.queue.together([], [[talkers.mattie_near, RrkAssets.P2_ENTRANCE_MAT_GREETING_SOUND]])
	screen.queue.together([[greeter, ["Seq3"]], [mattie, ["Rest"]]])
	var cut_talkers = [talkers.cut_one, talkers.cut_two]
	for ii in CUTS.size():
		screen.queue.then(_show_cut.bind(ii))
		screen.queue.together([[cuts[ii], ["DefSeq"]]], [[cut_talkers[ii], CUTS[ii][1]]])
	screen.queue.then(_return_from_cuts)
	screen.queue.play(walker, ["DefSeq"])
	screen.queue.then(walker.set_visible.bind(false))

func _show_cut(index: int) -> void:
	for player in cuts:
		player.visible = false
	var background_key: String = CUTS[index][2]
	if index == 0:
		screen.cursor_hidden = true
		screen.cover_scene(background_key, background_key)
	else:
		screen.show_scene(background_key, background_key)

func _return_from_cuts() -> void:
	for player in cuts:
		player.visible = false
	screen.uncover_scene()
	screen.cursor_hidden = false
	greeter.visible = false

func _leave_for_campsite(steps: Array[String]) -> void:
	if not _on_gateway_side():
		screen.queue.play(mattie, steps)
		return
	mattie.visible = false
	_stand(mattie_leaves, "Bye")
	if steps.size() == 1:
		screen.queue.play(mattie_leaves, steps)
		return
	screen.queue.together([], [[talkers.mattie_bye, RrkAssets.P2_ENTRANCE_MAT_BYE_SOUND]])
	screen.queue.together([], [[talkers.pierre, RrkAssets.P2_ENTRANCE_PIERRE_BYE_SOUND]])
	screen.queue.together([[pierre, [steps[2]]], [mattie_leaves, [steps[3]]]])

func _on_gateway_side() -> bool:
	return screen.arrival == RrkEntranceRules.Arrival.GATEWAY

func _is_mattie_busy() -> bool:
	if talkers.mattie_near.active or talkers.mattie_far.active:
		return true
	return mattie.playing and not mattie.sequence_name in ["Rest", "Rest2"]

func _is_pierre_busy() -> bool:
	if talkers.pierre.active or idle_pierre.visible:
		return true
	return pierre.playing and pierre.sequence_name != "Seq3"

func _flush() -> void:
	screen.props.stop_lenny()
	screen.queue.clear()
	_stop_talkers()

func _stop_talkers() -> void:
	for talker in talkers.values():
		talker.stop()

func _talker(player: RrkAnimationPlayer, talking: String, resting: String) -> RrkEntranceTalker:
	return RrkEntranceTalker.new(screen, player, talking, resting, "")

func _hidden(sheet_key: String, layer: int) -> RrkAnimationPlayer:
	var player: RrkAnimationPlayer = screen.load_sheet(sheet_key, layer)
	player.visible = false
	return player

func _stand(player: RrkAnimationPlayer, sequence_name: String) -> void:
	var placement: Dictionary = player.sequences[sequence_name].placements[0]
	player.visible = true
	player.set_placed_position(Vector2i(int(placement.x), int(placement.y)))
	player.show_cel(int(placement.frame))

func _add_over_spot(spot_name: String, player: RrkAnimationPlayer) -> void:
	screen.hotspots.add_predicate(spot_name, Rect2i(Vector2i.ZERO, RrkAssets.NATIVE_SIZE), _is_over.bind(player))

func _is_over(point: Variant, player: RrkAnimationPlayer) -> bool:
	if not player.visible or player.current_cel < 0:
		return false
	return Rect2i(player.cel_origin, player.cel_regions[player.current_cel].size).has_point(point)

func _on_mattie_finished(sequence_name: String) -> void:
	if sequence_name == "Tail":
		mattie.play_sequence("Rest")

func _on_idle_pierre_finished(_sequence_name: String) -> void:
	idle_pierre.visible = false
	if screen.host_present and not screen.leaving:
		_stand(pierre, "Seq3")
