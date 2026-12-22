class_name RrkLumberEntrance
extends RrkEntrancePath

const MATTIE_SPOT = "mattie"
const BABS_SPOT = "babs"
const VISITED_INDEX = 7
const IDLE_BOOK = 4
const IDLE_BABS = 5
const IDLE_MATTIE = 6
const CUTS = [
	[RrkAssets.P3_ENTRANCE_BABS_CUT, RrkAssets.P3_ENTRANCE_BABS_CUT_SOUND, RrkAssets.P3_ENTRANCE_CUT_ONE_BACKGROUND],
	[RrkAssets.P3_ENTRANCE_MAT_CUT, RrkAssets.P3_ENTRANCE_MAT_CUT_SOUND, RrkAssets.P3_ENTRANCE_CUT_TWO_BACKGROUND],
]

var basket: RrkAnimationPlayer = null
var mattie: RrkAnimationPlayer = null
var mattie_speaks: RrkAnimationPlayer = null
var mattie_stands: RrkAnimationPlayer = null
var mattie_leaves: RrkAnimationPlayer = null
var babs_intro: RrkAnimationPlayer = null
var babs_talks: RrkAnimationPlayer = null
var babs_stands: RrkAnimationPlayer = null
var babs_walks_off: RrkAnimationPlayer = null
var cuts: Array = []
var standing: RrkAnimationPlayer = null
var talkers: Dictionary = {}
var lines: Dictionary = {}

func background() -> String:
	return RrkAssets.P3_ENTRANCE_MAIN_BACKGROUND

func music() -> String:
	return RrkAssets.P3_ENTRANCE_MUSIC_SOUND

func lenny_sheet() -> String:
	return RrkAssets.P3_ENTRANCE_LENNY

func lenny_rest() -> String:
	return "Idle"

func lenny_layer() -> int:
	return RrkAssets.P3_ENTRANCE_LENNY_LAYER

func clock_sheet() -> String:
	return RrkAssets.P3_ENTRANCE_BOOK

func clock_sequence() -> String:
	return "Animate"

func clock_line() -> String:
	return RrkAssets.P3_ENTRANCE_MAT_BOOK_SOUND

func clock_layer() -> int:
	return RrkAssets.P3_ENTRANCE_DEFAULT_LAYER

func default_layer() -> int:
	return RrkAssets.P3_ENTRANCE_DEFAULT_LAYER

func prop_table() -> Array:
	return RrkAssets.P3_ENTRANCE_PROPS

func story_follows_walk() -> bool:
	return false

func campsite_region() -> Rect2i:
	return RrkAssets.P3_ENTRANCE_CAMPSITE_REGION

func site_region() -> Rect2i:
	return RrkAssets.P3_ENTRANCE_SITE_REGION

func visited_index() -> int:
	return VISITED_INDEX

func idle_draws() -> int:
	return RrkLumberEntranceRules.IDLE_DRAWS

func build() -> void:
	basket = _hidden(RrkAssets.P3_ENTRANCE_BASKET, default_layer())
	mattie = _hidden(RrkAssets.P3_ENTRANCE_MAT, default_layer())
	mattie_speaks = _hidden(RrkAssets.P3_ENTRANCE_MAT_SPEAKS, default_layer())
	mattie_stands = _hidden(RrkAssets.P3_ENTRANCE_MAT_STANDS, default_layer())
	mattie_leaves = _hidden(RrkAssets.P3_ENTRANCE_MAT_LEAVES, default_layer())
	babs_intro = _hidden(RrkAssets.P3_ENTRANCE_BABS_INTRO, default_layer())
	babs_talks = _hidden(RrkAssets.P3_ENTRANCE_BABS_TALKS, RrkAssets.P3_ENTRANCE_BABS_LAYER)
	babs_stands = _hidden(RrkAssets.P3_ENTRANCE_BABS_STANDS, RrkAssets.P3_ENTRANCE_BABS_LAYER)
	babs_walks_off = _hidden(RrkAssets.P3_ENTRANCE_BABS_WALKS_OFF, RrkAssets.P3_ENTRANCE_BABS_LAYER)
	for cut in CUTS:
		cuts.append(_hidden(cut[0], default_layer()))
	talkers = {
		"mattie_near": RrkEntranceTalker.new(screen, mattie_speaks, "Talk", "Idle", ""),
		"mattie_far": RrkEntranceTalker.new(screen, mattie, "Talk", "StartTalk", "StartTalk"),
		"babs": RrkEntranceTalker.new(screen, babs_talks, "Talk", "Idle", ""),
	}
	lines = {
		"babs_intro": RrkEntranceSheetLine.new(babs_intro, "Intro"),
		"mattie_greeting": RrkEntranceSheetLine.new(mattie_speaks, "Movie1"),
		"cut_one": RrkEntranceSheetLine.new(cuts[0], "Talk"),
		"cut_two": RrkEntranceSheetLine.new(cuts[1], "Talk"),
		"babs_goodbye": RrkEntranceSheetLine.new(babs_walks_off, "Movie4"),
		"mattie_welcome": RrkEntranceSheetLine.new(mattie_stands, "Animate"),
		"mattie_yup": RrkEntranceSheetLine.new(mattie_stands, "Yup"),
		"babs_welcome": RrkEntranceSheetLine.new(babs_talks, "Animate"),
	}
	standing = mattie
	screen.pool.finished.connect(_on_clip_finished)
	babs_walks_off.placement_entered.connect(_on_babs_placement.bind(RrkAssets.P3_ENTRANCE_BABS4_BASKET_PLACEMENT))
	babs_stands.placement_entered.connect(_on_babs_placement.bind(RrkAssets.P3_ENTRANCE_BABS11_BASKET_PLACEMENT))
	_add_over_spot(MATTIE_SPOT, [mattie, mattie_stands])
	_add_over_spot(BABS_SPOT, [babs_stands])

func arrive_from_gateway() -> void:
	var first_visit = _is_first_visit()
	screen.host_present = RrkLumberEntranceRules.host_present(screen.arrival, first_visit, screen.host_present)
	_stand(basket, "StandStill")
	if first_visit:
		_queue_first_visit()
	else:
		_queue_later_visit()

func prepare_site_arrival() -> void:
	screen.host_present = false
	_stand_on_site()

func arrive_from_learn() -> void:
	if not _on_gateway_side():
		_stand_on_site()
		return
	_stand_end(mattie_stands, "Animate")
	standing = mattie_stands
	if screen.host_present:
		_show_host()

func stop_cast() -> void:
	for speaker in talkers.values() + lines.values():
		speaker.stop()
	for player in _cast():
		if player.playing:
			player.show_cel(player.current_cel)
	for player in [mattie, mattie_speaks, mattie_stands, mattie_leaves, babs_intro, babs_talks, babs_stands, babs_walks_off, basket] + cuts:
		player.visible = false
	standing.visible = true
	if screen.host_present:
		_show_host()

func leave(exit: RrkEntranceRules.Exit) -> void:
	var steps = RrkLumberEntranceRules.exit_steps(screen.arrival, exit, screen.host_present, _is_first_visit())
	if exit == RrkEntranceRules.Exit.CAMPSITE:
		if not steps.is_empty():
			screen.queue.play(mattie, steps)
		return
	if not _on_gateway_side():
		screen.queue.play(mattie, steps)
		return
	standing.visible = false
	var mattie_steps = steps.filter(func(step): return step != "Animate")
	var chains: Array = [[mattie_leaves, mattie_steps]]
	if steps.has("Animate"):
		chains.append([babs_stands, ["Animate"]])
	screen.queue.together(chains)
	if RrkLumberEntranceRules.checks_story(screen.arrival, exit):
		var talks = screen.story_talks()
		if not talks.is_empty():
			screen.queue.together([], talks)

func click(spot_name: String) -> void:
	if spot_name == MATTIE_SPOT:
		click_mattie()
	elif spot_name == BABS_SPOT:
		click_babs()

func click_mattie() -> void:
	var clip = RrkLumberEntranceRules.mattie_click_clip(screen.arrival, screen.session().counter(screen.path))
	screen.run_locked(_queue_mattie_line.bind(clip))

func click_babs() -> void:
	if screen.host_present:
		screen.run_locked(_queue_babs_line)

func idle(value: int) -> void:
	if value < RrkAssets.P3_ENTRANCE_IDLE_PROPS.size():
		screen.props.press(RrkAssets.P3_ENTRANCE_IDLE_PROPS[value])
		return
	match value:
		IDLE_BOOK:
			screen.props.shine_clock()
		IDLE_BABS:
			click_babs()
		IDLE_MATTIE:
			click_mattie()

func is_talking() -> bool:
	return (talkers.values() + lines.values()).any(func(speaker): return speaker.active)

func on_sound_finished(finished_handle: int) -> void:
	for talker in talkers.values():
		talker.on_sound_finished(finished_handle)

func remember() -> void:
	screen.session().mark_visited(VISITED_INDEX)

func release() -> void:
	if screen != null and screen.pool.finished.is_connected(_on_clip_finished):
		screen.pool.finished.disconnect(_on_clip_finished)
	super()

func _queue_first_visit() -> void:
	_stand(babs_intro, "Intro")
	screen.queue.play(mattie, ["Enter"])
	_queue_line("babs_intro", RrkAssets.P3_ENTRANCE_BABS_GREETING_SOUND)
	screen.queue.then(mattie.set_visible.bind(false))
	_queue_line("mattie_greeting", RrkAssets.P3_ENTRANCE_MAT_GREETING_SOUND)
	for ii in CUTS.size():
		screen.queue.then(_show_cut.bind(ii))
		_queue_line(["cut_one", "cut_two"][ii], CUTS[ii][1])
	screen.queue.then(_return_from_cuts)
	_queue_line("babs_goodbye", RrkAssets.P3_ENTRANCE_BABS_GOODBYE_SOUND)
	screen.queue.then(babs_walks_off.set_visible.bind(false))

func _queue_later_visit() -> void:
	_stand(babs_talks, "Idle")
	screen.queue.play(mattie, ["Enter"])
	screen.queue.then(_swap_to_standing_mattie)
	_queue_line("mattie_welcome", RrkAssets.P3_ENTRANCE_MAT_WELCOME_SOUND)
	for step in RrkLumberEntranceRules.greeting_steps(screen.session().counter(screen.path)):
		match step:
			RrkLumberEntranceRules.STEP_BABS_WELCOME:
				_queue_line("babs_welcome", RrkAssets.P3_ENTRANCE_BABS_WELCOME_SOUND)
				screen.queue.then(_show_host)
			RrkLumberEntranceRules.STEP_MATTIE_YUP:
				_queue_line("mattie_yup", RrkAssets.P3_ENTRANCE_MAT_YUP_SOUND)
			RrkLumberEntranceRules.STEP_BABS_LATE:
				screen.queue.together([], [[talkers.babs, RrkAssets.P3_ENTRANCE_BABS_LATE_SOUND]])
				screen.queue.then(_show_host)

func _queue_line(line_name: String, clip: String) -> void:
	screen.queue.together([], [[lines[line_name], clip]])

func _queue_mattie_line(clip: String) -> void:
	if not _on_gateway_side():
		screen.queue.together([], [[talkers.mattie_far, clip]])
		return
	screen.queue.then(standing.set_visible.bind(false))
	screen.queue.together([], [[talkers.mattie_near, clip]])
	screen.queue.then(mattie_speaks.set_visible.bind(false))
	screen.queue.then(standing.set_visible.bind(true))

func _queue_babs_line() -> void:
	screen.queue.then(babs_stands.set_visible.bind(false))
	screen.queue.together([], [[talkers.babs, RrkAssets.P3_ENTRANCE_BABS_CLICK_SOUND]])
	screen.queue.then(_show_host)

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
	babs_intro.visible = false
	mattie_speaks.visible = false
	_stand_end(mattie, "Enter")

func _swap_to_standing_mattie() -> void:
	mattie.visible = false
	_stand_end(mattie_stands, "Animate")
	standing = mattie_stands

func _show_host() -> void:
	babs_talks.visible = false
	_stand(basket, "StandStill")
	_stand(babs_stands, "Animate")

func _stand_on_site() -> void:
	_stand(mattie, "StartTalk")
	standing = mattie

func _on_gateway_side() -> bool:
	return screen.arrival == RrkEntranceRules.Arrival.GATEWAY

func _is_first_visit() -> bool:
	return not screen.session().visited(VISITED_INDEX)

func _cast() -> Array:
	return [mattie, mattie_speaks, mattie_stands, mattie_leaves, babs_intro, babs_talks, babs_stands, babs_walks_off] + cuts

func _hidden(sheet_key: String, layer: int) -> RrkAnimationPlayer:
	var player: RrkAnimationPlayer = screen.load_sheet(sheet_key, layer)
	player.visible = false
	return player

func _stand(player: RrkAnimationPlayer, sequence_name: String) -> void:
	_pose(player, player.sequences[sequence_name].placements[0])

func _stand_end(player: RrkAnimationPlayer, sequence_name: String) -> void:
	_pose(player, player.sequences[sequence_name].placements.back())

func _pose(player: RrkAnimationPlayer, placement: Dictionary) -> void:
	player.visible = true
	player.set_placed_position(Vector2i(int(placement.x), int(placement.y)))
	player.show_cel(int(placement.frame))

func _add_over_spot(spot_name: String, players: Array) -> void:
	screen.hotspots.add_predicate(spot_name, Rect2i(Vector2i.ZERO, RrkAssets.NATIVE_SIZE), _is_over.bind(players))

func _is_over(point: Variant, players: Array) -> bool:
	for player in players:
		if player.visible and player.current_cel >= 0 and Rect2i(player.cel_origin, player.cel_regions[player.current_cel].size).has_point(point):
			return true
	return false

func _on_clip_finished(_handle: int, key: String) -> void:
	for line in lines.values():
		line.on_clip_finished(key)

func _on_babs_placement(_sequence_name: String, index: int, taken_at: int) -> void:
	if index >= taken_at:
		basket.visible = false
