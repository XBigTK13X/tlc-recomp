class_name RrkPaintEntrance
extends RrkEntrancePath

const MATTIE_SPOT = "mattie"
const BABY_SPOT = "baby"
const MAILBOX_SPOT = "mailbox"
const VISITED_INDEX = 10

var mailbox: RrkAnimationPlayer = null
var mailbox_flag: RrkAnimationPlayer = null
var mat_greets: RrkAnimationPlayer = null
var mat_after_cuts: RrkAnimationPlayer = null
var mat_stands: RrkAnimationPlayer = null
var mat_site: RrkAnimationPlayer = null
var mat_leaves: RrkAnimationPlayer = null
var mat_cut: RrkAnimationPlayer = null
var baby_greets: RrkAnimationPlayer = null
var baby_stands: RrkAnimationPlayer = null
var baby_walks_off: RrkAnimationPlayer = null
var baby_leaves_east: RrkAnimationPlayer = null
var baby_cut: RrkAnimationPlayer = null
var standing: RrkAnimationPlayer = null
var talkers: Dictionary = {}
var lines: Dictionary = {}

func background() -> String:
	return RrkAssets.P4_ENTRANCE_MAIN_BACKGROUND

func music() -> String:
	return RrkAssets.P4_ENTRANCE_MUSIC_SOUND

func lenny_sheet() -> String:
	return RrkAssets.P4_ENTRANCE_LENNY

func lenny_rest() -> String:
	return "Blink"

func lenny_layer() -> int:
	return RrkAssets.P4_ENTRANCE_FRONT_LAYER

func clock_sheet() -> String:
	return RrkAssets.P4_ENTRANCE_EASEL

func clock_sequence() -> String:
	return "Animate"

func clock_line() -> String:
	return RrkAssets.P4_ENTRANCE_MAT_EASEL_SOUND

func clock_layer() -> int:
	return RrkAssets.P4_ENTRANCE_FRONT_LAYER

func default_layer() -> int:
	return RrkAssets.P4_ENTRANCE_DEFAULT_LAYER

func prop_table() -> Array:
	return RrkAssets.P4_ENTRANCE_PROPS

func props_restart() -> bool:
	return false

func story_follows_walk() -> bool:
	return RrkPaintEntranceRules.checks_story(screen.arrival, RrkEntranceRules.Exit.SKILL_SITE)

func campsite_region() -> Rect2i:
	return RrkAssets.P4_ENTRANCE_CAMPSITE_REGION

func site_region() -> Rect2i:
	return RrkAssets.P4_ENTRANCE_SITE_REGION

func visited_index() -> int:
	return VISITED_INDEX

func idle_draws() -> int:
	return RrkPaintEntranceRules.IDLE_DRAWS

func build() -> void:
	mailbox = _hidden(RrkAssets.P4_ENTRANCE_MAILBOX, RrkAssets.P4_ENTRANCE_MAILBOX_LAYER)
	mailbox_flag = _hidden(RrkAssets.P4_ENTRANCE_MAILBOX, RrkAssets.P4_ENTRANCE_MAILBOX_LAYER)
	_stand(mailbox, RrkAssets.P4_ENTRANCE_MAILBOX_STILL_SEQUENCE)
	mat_greets = _hidden(RrkAssets.P4_ENTRANCE_MAT_GREETS, default_layer())
	mat_after_cuts = _hidden(RrkAssets.P4_ENTRANCE_MAT_AFTER_CUTS, default_layer())
	mat_stands = _hidden(RrkAssets.P4_ENTRANCE_MAT_STANDS, RrkAssets.P4_ENTRANCE_MAT_STANDS_LAYER)
	mat_site = _hidden(RrkAssets.P4_ENTRANCE_MAT, default_layer())
	mat_leaves = _hidden(RrkAssets.P4_ENTRANCE_MAT_LEAVES, RrkAssets.P4_ENTRANCE_LEAVING_LAYER)
	mat_cut = _hidden(RrkAssets.P4_ENTRANCE_MAT_CUT, default_layer())
	baby_greets = _hidden(RrkAssets.P4_ENTRANCE_BABY_GREETS, default_layer())
	baby_stands = _hidden(RrkAssets.P4_ENTRANCE_BABY_STANDS, RrkAssets.P4_ENTRANCE_BABY_LAYER)
	baby_walks_off = _hidden(RrkAssets.P4_ENTRANCE_BABY_WALKS_OFF, default_layer())
	baby_leaves_east = _hidden(RrkAssets.P4_ENTRANCE_BABY_LEAVES_EAST, RrkAssets.P4_ENTRANCE_BABY_LAYER)
	baby_cut = _hidden(RrkAssets.P4_ENTRANCE_BABY_CUT, default_layer())
	talkers = {
		"mattie_near": RrkEntranceTalker.new(screen, mat_stands, "Talk", "Idle", "StartTalk"),
		"mattie_far": RrkEntranceTalker.new(screen, mat_site, "Talk", "Idle", ""),
		"baby": RrkEntranceTalker.new(screen, baby_stands, "Talk", "Idle", ""),
	}
	lines = {
		"mattie_greeting_one": RrkEntranceSheetLine.new(mat_greets, "Movie1Part1"),
		"mattie_greeting_two": RrkEntranceSheetLine.new(mat_greets, "Movie1Part2"),
		"baby_greeting_one": RrkEntranceSheetLine.new(baby_greets, "Movie1Part1"),
		"baby_greeting_two": RrkEntranceSheetLine.new(baby_greets, "Movie1Part2"),
		"cut_one": RrkEntranceSheetLine.new(baby_cut, "Scene1"),
		"cut_two": RrkEntranceSheetLine.new(mat_cut, "MatCutScene1"),
		"cut_three": RrkEntranceSheetLine.new(baby_cut, "Animate"),
		"mattie_after_cuts": RrkEntranceSheetLine.new(mat_after_cuts, "Movie5Part1"),
		"baby_goodbye": RrkEntranceSheetLine.new(baby_walks_off, "Animate"),
		"mattie_later": RrkEntranceSheetLine.new(mat_stands, "Movie6"),
		"baby_later": RrkEntranceSheetLine.new(baby_stands, "Movie6"),
	}
	standing = mat_stands
	screen.pool.finished.connect(_on_clip_finished)
	_add_over_spot(MATTIE_SPOT, [mat_after_cuts, mat_stands, mat_site])
	_add_over_spot(BABY_SPOT, [baby_stands])
	_add_over_spot(MAILBOX_SPOT, [mailbox, mailbox_flag])

func arrive_from_gateway() -> void:
	var first_visit = _is_first_visit()
	screen.host_present = RrkPaintEntranceRules.host_present(screen.arrival, first_visit, screen.host_present)
	if first_visit:
		_queue_first_visit()
	else:
		_queue_later_visit()

func prepare_site_arrival() -> void:
	screen.host_present = false
	standing = mat_site

func arrive_from_site() -> void:
	screen.queue.play(mat_site, ["EnterFrom4D"])

func arrive_from_learn() -> void:
	standing = mat_stands if _on_gateway_side() else mat_site
	_stand(standing, "Idle")
	if screen.host_present:
		_stand(baby_stands, "Idle")

func stop_cast() -> void:
	for speaker in talkers.values() + lines.values():
		speaker.stop()
	for player in _cast():
		if player.playing:
			player.show_cel(player.current_cel)

func leave(exit: RrkEntranceRules.Exit) -> void:
	var steps = RrkPaintEntranceRules.exit_steps(screen.arrival, exit, screen.host_present, _is_first_visit())
	if steps.is_empty():
		return
	if not _on_gateway_side():
		screen.queue.play(mat_site, steps)
		return
	standing.visible = false
	var chains: Array = [[mat_leaves, [steps[0]]]]
	if steps.size() > 1:
		baby_stands.visible = false
		chains.append([baby_leaves_east, [steps[1]]])
	screen.queue.together(chains)

func click(spot_name: String) -> void:
	match spot_name:
		MATTIE_SPOT:
			click_mattie()
		BABY_SPOT:
			click_baby()
		MAILBOX_SPOT:
			play_mailbox()

func click_mattie() -> void:
	var clip = RrkPaintEntranceRules.mattie_click_clip(screen.arrival, _is_first_visit(), screen.session().counter(screen.path))
	screen.run_locked(_queue_mattie_line.bind(clip))

func click_baby() -> void:
	if screen.host_present:
		screen.run_locked(_queue_baby_line)

func play_mailbox() -> void:
	if mailbox_flag.playing:
		return
	mailbox_flag.visible = true
	mailbox_flag.play_sequence("Animate")

func idle(value: int) -> void:
	var action = RrkPaintEntranceRules.idle_action(value, screen.arrival, _is_first_visit(), screen.host_present)
	match action:
		RrkPaintEntranceRules.IDLE_FLOWERS, RrkPaintEntranceRules.IDLE_BEE:
			screen.props.press(action)
		RrkPaintEntranceRules.IDLE_MAILBOX:
			play_mailbox()
		RrkPaintEntranceRules.IDLE_EASEL:
			screen.props.shine_clock()
		RrkPaintEntranceRules.IDLE_MATTIE:
			click_mattie()
		RrkPaintEntranceRules.IDLE_BABY:
			click_baby()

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
	_stand(baby_greets, "Movie1Part1")
	screen.queue.play(mat_greets, ["Movie1Enter"])
	_queue_line("mattie_greeting_one", RrkAssets.P4_ENTRANCE_MAT_GREETING_ONE_SOUND)
	_queue_line("mattie_greeting_two", RrkAssets.P4_ENTRANCE_MAT_GREETING_TWO_SOUND)
	_queue_line("baby_greeting_one", RrkAssets.P4_ENTRANCE_BABY_GREETING_ONE_SOUND)
	screen.queue.then(screen.play_clip.bind(RrkAssets.P4_ENTRANCE_BABY_GREETING_TWO_SOUND))
	_queue_line("baby_greeting_two", RrkAssets.P4_ENTRANCE_BABY_GREETING_TWO_SOUND)
	screen.queue.then(_show_first_cut)
	_queue_line("cut_one", RrkAssets.P4_ENTRANCE_BABY_CUT_TWO_SOUND)
	screen.queue.then(_show_cut.bind(baby_cut, RrkAssets.P4_ENTRANCE_CUT_TWO_BACKGROUND))
	_queue_line("cut_two", RrkAssets.P4_ENTRANCE_MAT_CUT_SOUND)
	screen.queue.then(_show_cut.bind(mat_cut, RrkAssets.P4_ENTRANCE_CUT_ONE_BACKGROUND))
	_queue_line("cut_three", RrkAssets.P4_ENTRANCE_BABY_CUT_THREE_SOUND)
	screen.queue.then(_return_from_cuts)
	_queue_line("mattie_after_cuts", RrkAssets.P4_ENTRANCE_MAT_AFTER_CUTS_SOUND)
	screen.queue.then(baby_stands.set_visible.bind(false))
	_queue_line("baby_goodbye", RrkAssets.P4_ENTRANCE_BABY_WALKS_OFF_SOUND)
	screen.queue.then(baby_walks_off.set_visible.bind(false))

func _queue_later_visit() -> void:
	_stand(baby_stands, "Movie6")
	screen.queue.together([], [
		[lines.mattie_later, RrkAssets.P4_ENTRANCE_MAT_LATER_SOUND],
		[lines.baby_later, RrkAssets.P4_ENTRANCE_BABY_LATER_SOUND],
	])

func _queue_line(line_name: String, clip: String) -> void:
	screen.queue.together([], [[lines[line_name], clip]])

func _queue_mattie_line(clip: String) -> void:
	if not _on_gateway_side():
		screen.queue.together([], [[talkers.mattie_far, clip]])
		return
	var swaps = standing != mat_stands
	if swaps:
		screen.queue.then(standing.set_visible.bind(false))
		screen.queue.then(_stand.bind(mat_stands, "Idle"))
	screen.queue.together([], [[talkers.mattie_near, clip]])
	if swaps:
		screen.queue.then(mat_stands.set_visible.bind(false))
		screen.queue.then(standing.set_visible.bind(true))

func _queue_baby_line() -> void:
	screen.queue.together([], [[talkers.baby, RrkPaintEntranceRules.baby_click_clip(screen.session().counter(screen.path))]])

func _show_first_cut() -> void:
	screen.cursor_hidden = true
	screen.cover_scene(RrkAssets.P4_ENTRANCE_CUT_ONE_BACKGROUND, RrkAssets.P4_ENTRANCE_CUT_ONE_BACKGROUND)

func _show_cut(finished_player: RrkAnimationPlayer, background_key: String) -> void:
	finished_player.visible = false
	screen.show_scene(background_key, background_key)

func _return_from_cuts() -> void:
	baby_cut.visible = false
	screen.uncover_scene()
	screen.cursor_hidden = false
	mat_greets.visible = false
	baby_greets.visible = false
	_stand(baby_stands, "Idle")
	standing = mat_after_cuts

func _on_gateway_side() -> bool:
	return screen.arrival == RrkEntranceRules.Arrival.GATEWAY

func _is_first_visit() -> bool:
	return not screen.session().visited(VISITED_INDEX)

func _cast() -> Array:
	return [mailbox_flag, mat_greets, mat_after_cuts, mat_stands, mat_site, mat_leaves, mat_cut, baby_greets, baby_stands, baby_walks_off, baby_leaves_east, baby_cut]

func _hidden(sheet_key: String, layer: int) -> RrkAnimationPlayer:
	var player: RrkAnimationPlayer = screen.load_sheet(sheet_key, layer)
	player.visible = false
	return player

func _stand(player: RrkAnimationPlayer, sequence_name: String) -> void:
	var placement: Dictionary = player.sequences[sequence_name].placements[0]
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
