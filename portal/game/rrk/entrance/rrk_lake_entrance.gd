class_name RrkLakeEntrance
extends RrkEntrancePath

const MATTIE_SPOT = "mattie"
const READER_SPOT = "reader"
const BARREL_SPOT = "barrel"
const SQUIRREL_SPOT = "squirrel"
const VISITED_INDEX = 13
const IDLE_TICKS = 150

var mattie: RrkAnimationPlayer = null
var mattie_cut: RrkAnimationPlayer = null
var barrel: RrkAnimationPlayer = null
var squirrel: RrkAnimationPlayer = null
var waterfall: RrkAnimationPlayer = null
var reader_arrives: RrkAnimationPlayer = null
var reader_host: RrkAnimationPlayer = null
var reader_clicked: RrkAnimationPlayer = null
var waver: RrkAnimationPlayer = null
var reader_cut: RrkAnimationPlayer = null
var idle_reader: RrkAnimationPlayer = null
var paddler: RrkAnimationPlayer = null
var canoe_one: RrkAnimationPlayer = null
var canoe_two: RrkAnimationPlayer = null
var talkers: Dictionary = {}
var exits: RrkLakeEntranceExits = null
var far = false

func background() -> String:
	return RrkAssets.P5_ENTRANCE_MAIN_BACKGROUND

func music() -> String:
	return RrkAssets.P5_ENTRANCE_MUSIC_SOUND

func lenny_sheet() -> String:
	return RrkAssets.P5_ENTRANCE_LENNY

func lenny_start() -> String:
	return "DefSeq"

func lenny_limit() -> int:
	return RrkLakeEntranceRules.LENNY_LIMIT

func default_layer() -> int:
	return _depth(RrkAssets.P5_ENTRANCE_DEFAULT_LAYER)

func prop_table() -> Array:
	return RrkAssets.P5_ENTRANCE_PROPS

func props_restart() -> bool:
	return false

func story_follows_walk() -> bool:
	return RrkLakeEntranceRules.checks_story(far, RrkEntranceRules.Exit.SKILL_SITE)

func campsite_region() -> Rect2i:
	return RrkAssets.P5_ENTRANCE_CAMPSITE_REGION

func site_region() -> Rect2i:
	return RrkAssets.P5_ENTRANCE_SITE_REGION

func learn_region() -> Rect2i:
	return RrkAssets.P5_ENTRANCE_LEARN_REGION

func visited_index() -> int:
	return VISITED_INDEX

func idle_ticks() -> int:
	return IDLE_TICKS

func idle_draws() -> int:
	return RrkLakeEntranceRules.IDLE_DRAWS

func idle_repeats() -> bool:
	return true

func build() -> void:
	waterfall = screen.load_sheet(RrkAssets.P5_ENTRANCE_WATERFALL, _depth(RrkAssets.P5_ENTRANCE_WATERFALL_LAYER))
	waterfall.play_sequence("DefSeq")
	barrel = screen.load_sheet(RrkAssets.P5_ENTRANCE_BARREL, default_layer())
	_stand(barrel, "DefSeq")
	squirrel = _hidden(RrkAssets.P5_ENTRANCE_SQUIRREL, _depth(RrkAssets.P5_ENTRANCE_SQUIRREL_LAYER))
	squirrel.sequence_finished.connect(_on_squirrel_finished)
	canoe_one = _hidden(RrkAssets.P5_ENTRANCE_CANOE, default_layer())
	_stand(canoe_one, "DefSeq", 0)
	canoe_two = _hidden(RrkAssets.P5_ENTRANCE_CANOE, _depth(RrkAssets.P5_ENTRANCE_CANOE_TWO_LAYER))
	_stand(canoe_two, "DefSeq", 1)
	canoe_one.visible = false
	canoe_two.visible = false
	var reader_layer = _depth(RrkAssets.P5_ENTRANCE_READER_LAYER)
	reader_arrives = _hidden(RrkAssets.P5_ENTRANCE_READER_ARRIVES, reader_layer)
	reader_host = _hidden(RrkAssets.P5_ENTRANCE_READER_HOST, reader_layer)
	reader_clicked = _hidden(RrkAssets.P5_ENTRANCE_READER_CLICKED, reader_layer)
	waver = _hidden(RrkAssets.P5_ENTRANCE_READER_WAVES, reader_layer)
	idle_reader = _hidden(RrkAssets.P5_ENTRANCE_READER_IDLE, reader_layer)
	paddler = _hidden(RrkAssets.P5_ENTRANCE_READER_PADDLES, reader_layer)
	mattie = _hidden(RrkAssets.P5_ENTRANCE_MAT, _depth(RrkAssets.P5_ENTRANCE_MAT_LAYER))
	mattie_cut = _hidden(RrkAssets.P5_ENTRANCE_MAT_CUT, default_layer())
	reader_cut = _hidden(RrkAssets.P5_ENTRANCE_READER_CUT, default_layer())
	talkers = {
		"mattie_near": RrkEntranceTalker.new(screen, mattie, "Talk", "EndTalk", "StartTalk"),
		"mattie_far": RrkEntranceTalker.new(screen, mattie, "ShrugTalk", "ShrugEndTalk", "ShrugStartTalk"),
		"reader_host": RrkEntranceTalker.new(screen, reader_host, "Talk", "EndTalk", "StartTalk"),
		"reader_clicked": RrkEntranceTalker.new(screen, reader_clicked, "Talk", "EndTalk", "StartTalk"),
		"reader_cut_one": RrkEntranceTalker.new(screen, reader_cut, "Talk0", "", ""),
		"reader_cut_two": RrkEntranceTalker.new(screen, reader_cut, "Talk1", "", ""),
		"mattie_cut": RrkEntranceTalker.new(screen, mattie_cut, "Talk0", "", ""),
	}
	exits = RrkLakeEntranceExits.new(self)
	screen.hotspots.add_rect(BARREL_SPOT, RrkAssets.P5_ENTRANCE_BARREL_REGION)
	screen.hotspots.add_rect(SQUIRREL_SPOT, RrkAssets.P5_ENTRANCE_SQUIRREL_REGION)
	_add_over_spot(MATTIE_SPOT, mattie)
	_add_over_spot(READER_SPOT, idle_reader)

func arrive_from_gateway() -> void:
	var first_visit = _is_first_visit()
	far = false
	screen.host_present = RrkLakeEntranceRules.host_present(screen.arrival, first_visit, screen.host_present)
	exits.show_canoes(true)
	if first_visit:
		_queue_first_visit()
	else:
		stand_reader_host()
		_queue_greeted_walk("EnterFromLeft")

func prepare_site_arrival() -> void:
	far = true
	screen.host_present = false

func arrive_from_site() -> void:
	screen.queue.play(mattie, ["EnterFromRight"])

func arrive_from_learn() -> void:
	far = false
	if not screen.host_present:
		screen.queue.play(mattie, ["FromLibrary"])
		return
	exits.show_canoes(true)
	stand_reader_host()
	_queue_greeted_walk("FromLibrary")

func leave(exit: RrkEntranceRules.Exit) -> void:
	exits.leave(exit)

func leave_for_learn() -> void:
	exits.leave_for_learn()

func stop_cast() -> void:
	_stop_lines()
	for player in [mattie, reader_arrives, reader_host, waver, paddler]:
		if player.playing:
			player.show_cel(player.current_cel)

func interrupt_for_lenny() -> void:
	_stop_lines()

func click(spot_name: String) -> void:
	match spot_name:
		MATTIE_SPOT:
			click_mattie()
		READER_SPOT:
			click_reader()
		BARREL_SPOT:
			play_once(barrel)
		SQUIRREL_SPOT:
			play_once(squirrel)

func click_mattie() -> void:
	screen.props.stop_lenny()
	_stop_reader_line()
	var talker: RrkEntranceTalker = talkers.mattie_far if far else talkers.mattie_near
	mattie.visible = true
	talker.say(RrkLakeEntranceRules.mattie_click_clip(far, _is_first_visit()))

func click_reader() -> void:
	if paddler.playing or not idle_reader.visible:
		return
	screen.props.stop_lenny()
	_stop_mattie_line()
	idle_reader.visible = false
	reader_clicked.visible = true
	talkers.reader_clicked.say(RrkAssets.P5_ENTRANCE_READER_CLICK_SOUND, show_idle_reader)

func play_once(player: RrkAnimationPlayer) -> void:
	if player.playing:
		return
	player.visible = true
	player.play_sequence("DefSeq")

func idle(value: int) -> void:
	var action = RrkLakeEntranceRules.idle_action(value, far, idle_reader.visible)
	match action:
		RrkLakeEntranceRules.IDLE_MATTIE:
			click_mattie()
		RrkLakeEntranceRules.IDLE_SQUIRREL:
			play_once(squirrel)
		RrkLakeEntranceRules.IDLE_READER:
			click_reader()
		RrkLakeEntranceRules.IDLE_SNEEZE, RrkLakeEntranceRules.IDLE_YAWN, RrkLakeEntranceRules.IDLE_PLANT:
			screen.props.press(action)
		RrkLakeEntranceRules.IDLE_TAIL:
			mattie.play_sequence("TailWag")
		RrkLakeEntranceRules.IDLE_BARREL:
			play_once(barrel)

func is_talking() -> bool:
	return talkers.values().any(func(talker): return talker.active)

func on_sound_finished(finished_handle: int) -> void:
	for talker in talkers.values():
		talker.on_sound_finished(finished_handle)

func remember() -> void:
	screen.session().mark_visited(VISITED_INDEX)

func stand_reader_host() -> void:
	_stand(reader_host, "StartTalk")

func show_idle_reader() -> void:
	reader_clicked.visible = false
	reader_host.visible = false
	idle_reader.visible = true
	idle_reader.play_sequence("DefSeq")

func hide_reader() -> void:
	for player in [idle_reader, reader_host, reader_clicked]:
		player.visible = false

func _queue_greeted_walk(walk: String) -> void:
	screen.queue.play(mattie, [walk])
	screen.queue.together([], [[talkers.reader_host, RrkAssets.P5_ENTRANCE_READER_GREETING_SOUND]])
	screen.queue.then(show_idle_reader)

func _queue_first_visit() -> void:
	screen.queue.play(mattie, ["EnterFromLeft"])
	screen.queue.play(reader_arrives, ["DefSeq"])
	_queue_line("mattie_near", RrkAssets.P5_ENTRANCE_MAT_WELCOME_SOUND)
	screen.queue.then(_show_first_cut)
	_queue_line("reader_cut_one", RrkAssets.P5_ENTRANCE_READER_CUT_ONE_SOUND)
	screen.queue.then(_show_cut.bind(reader_cut, RrkAssets.P5_ENTRANCE_CUT_MAT_BACKGROUND))
	_queue_line("mattie_cut", RrkAssets.P5_ENTRANCE_MAT_CUT_SOUND)
	screen.queue.then(_show_cut.bind(mattie_cut, RrkAssets.P5_ENTRANCE_CUT_READER_BACKGROUND))
	_queue_line("reader_cut_two", RrkAssets.P5_ENTRANCE_READER_CUT_TWO_SOUND)
	screen.queue.then(_return_from_cuts)
	_queue_line("mattie_near", RrkAssets.P5_ENTRANCE_MAT_AFTER_CUTS_SOUND)
	_queue_line("reader_host", RrkAssets.P5_ENTRANCE_READER_LEAVING_SOUND)
	screen.queue.then(reader_host.set_visible.bind(false))
	exits.queue_paddle()

func _queue_line(talker_name: String, clip: String) -> void:
	screen.queue.together([], [[talkers[talker_name], clip]])

func _show_first_cut() -> void:
	screen.cursor_hidden = true
	screen.cover_scene(RrkAssets.P5_ENTRANCE_CUT_READER_BACKGROUND, RrkAssets.P5_ENTRANCE_CUT_READER_BACKGROUND)

func _show_cut(finished_player: RrkAnimationPlayer, background_key: String) -> void:
	finished_player.visible = false
	screen.show_scene(background_key, background_key)

func _return_from_cuts() -> void:
	reader_cut.visible = false
	screen.uncover_scene()
	screen.cursor_hidden = false
	reader_arrives.visible = false
	stand_reader_host()

func _stop_lines() -> void:
	_stop_reader_line()
	_stop_mattie_line()
	for talker in talkers.values():
		talker.stop()

func _stop_mattie_line() -> void:
	talkers.mattie_near.stop()
	talkers.mattie_far.stop()

func _stop_reader_line() -> void:
	if talkers.reader_clicked.active:
		talkers.reader_clicked.stop()
		show_idle_reader()

func _on_squirrel_finished(_sequence_name: String) -> void:
	squirrel.visible = false

func _is_first_visit() -> bool:
	return not screen.session().visited(VISITED_INDEX)

func _depth(layer: int) -> int:
	return RrkAssets.P5_ENTRANCE_DEPTH_BASE - layer

func _hidden(sheet_key: String, layer: int) -> RrkAnimationPlayer:
	var player: RrkAnimationPlayer = screen.load_sheet(sheet_key, layer)
	player.visible = false
	return player

func _stand(player: RrkAnimationPlayer, sequence_name: String, placement_index: int = 0) -> void:
	var placement: Dictionary = player.sequences[sequence_name].placements[placement_index]
	player.visible = true
	player.set_placed_position(Vector2i(int(placement.x), int(placement.y)))
	player.show_cel(int(placement.frame))

func _add_over_spot(spot_name: String, player: RrkAnimationPlayer) -> void:
	screen.hotspots.add_predicate(spot_name, Rect2i(Vector2i.ZERO, RrkAssets.NATIVE_SIZE), _is_over.bind(player))

func _is_over(point: Variant, player: RrkAnimationPlayer) -> bool:
	return player.visible and player.current_cel >= 0 and Rect2i(player.cel_origin, player.cel_regions[player.current_cel].size).has_point(point)
