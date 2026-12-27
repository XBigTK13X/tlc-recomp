class_name RrkCampEntrance
extends RrkEntrancePath

const MATTIE_SPOT = "mattie"
const READER_SPOT = "reader"
const VISITED_INDEX = 1
const MATTIE_WALKER = 0
const MATTIE_CONVERSATION = 1
const MATTIE_NEAR = 2
const MATTIE_FAR = 4
const READER_STANDING = 0
const READER_FIRST_VISIT = 1
const READER_AFTER_CUTS = 2
const READER_LATER_VISIT = 3
const READER_CLICKED = 4
const READER_LEAVING = 6
const MATTIE_SHEETS = {MATTIE_WALKER: RrkAssets.P1_ENTRANCE_MAT, MATTIE_CONVERSATION: RrkAssets.P1_ENTRANCE_MAT_TALK_ONE, MATTIE_NEAR: RrkAssets.P1_ENTRANCE_MAT_NEAR, MATTIE_FAR: RrkAssets.P1_ENTRANCE_MAT}
const READER_SHEETS = {
	READER_STANDING: [RrkAssets.P1_ENTRANCE_READER_IDLE, "Idle"],
	READER_FIRST_VISIT: [RrkAssets.P1_ENTRANCE_READER_FIRST, "Movie1"],
	READER_AFTER_CUTS: [RrkAssets.P1_ENTRANCE_READER_LEAVES_TALK, "Movie2"],
	READER_LATER_VISIT: [RrkAssets.P1_ENTRANCE_READER_RETURN, "Movie3"],
	READER_CLICKED: [RrkAssets.P1_ENTRANCE_READER_CLICKED, "Movie6"],
	READER_LEAVING: [RrkAssets.P1_ENTRANCE_READER_GOODBYE, "Movie8"],
}
const CUTS = [
	[RrkAssets.P1_ENTRANCE_READER_CUT_ONE, "Cut1", RrkAssets.P1_ENTRANCE_CUT_ONE_BACKGROUND],
	[RrkAssets.P1_ENTRANCE_MAT_CUT, "Cut", RrkAssets.P1_ENTRANCE_CUT_TWO_BACKGROUND],
	[RrkAssets.P1_ENTRANCE_READER_CUT_THREE, "Cut3", RrkAssets.P1_ENTRANCE_CUT_THREE_BACKGROUND],
]

var matties: Dictionary = {}
var readers: Dictionary = {}
var cuts: Array = []
var near_talker: RrkEntranceTalker = null
var far_talker: RrkEntranceTalker = null
var mattie_number = MATTIE_WALKER
var reader_number = -1

func background() -> String:
	return RrkAssets.P1_ENTRANCE_MAIN_BACKGROUND

func music() -> String:
	return RrkAssets.P1_ENTRANCE_MUSIC_SOUND

func lenny_sheet() -> String:
	return RrkAssets.P1_ENTRANCE_LENNY

func clock_sheet() -> String:
	return RrkAssets.P1_ENTRANCE_CLOCK

func clock_line() -> String:
	return RrkAssets.P1_ENTRANCE_MAT_CLOCK_SOUND

func clock_layer() -> int:
	return RrkAssets.P1_ENTRANCE_CLOCK_LAYER

func default_layer() -> int:
	return RrkAssets.P1_ENTRANCE_DEFAULT_LAYER

func spot_layers() -> Dictionary:
	return {MATTIE_SPOT: RrkAssets.P1_ENTRANCE_MAT_LAYER, READER_SPOT: default_layer()}

func prop_table() -> Array:
	return RrkAssets.P1_ENTRANCE_PROPS

func campsite_region() -> Rect2i:
	return RrkAssets.P1_ENTRANCE_WEST_REGION

func site_region() -> Rect2i:
	return RrkAssets.P1_ENTRANCE_SOUTHEAST_REGION

func visited_index() -> int:
	return VISITED_INDEX

func build() -> void:
	for number in MATTIE_SHEETS:
		matties[number] = _hidden(MATTIE_SHEETS[number], RrkAssets.P1_ENTRANCE_MAT_LAYER)
	for number in READER_SHEETS:
		readers[number] = _hidden(READER_SHEETS[number][0], default_layer())
	for cut in CUTS:
		cuts.append(_hidden(cut[0], default_layer()))
	near_talker = RrkEntranceTalker.new(screen, matties[MATTIE_NEAR])
	far_talker = RrkEntranceTalker.new(screen, matties[MATTIE_FAR])
	for number in [READER_FIRST_VISIT, READER_LATER_VISIT, READER_CLICKED]:
		readers[number].sequence_finished.connect(_on_reader_finished.bind(number))
	_add_over_spot(MATTIE_SPOT, matties[MATTIE_WALKER])
	_add_over_spot(READER_SPOT, readers[READER_STANDING])

func arrive_from_gateway() -> void:
	screen.host_present = true
	var first_visit = not screen.session().visited(VISITED_INDEX)
	var opening_reader = READER_FIRST_VISIT if first_visit else READER_LATER_VISIT
	show_mattie(MATTIE_WALKER)
	show_reader(opening_reader)
	screen.queue.play(matties[MATTIE_WALKER], ["Enter"])
	if not first_visit:
		screen.queue.play(readers[READER_LATER_VISIT], ["Movie3"])
		return
	screen.queue.then(_start_conversation)
	screen.queue.together([[readers[READER_FIRST_VISIT], ["Movie1"]], [matties[MATTIE_CONVERSATION], ["Movie1"]]])
	for ii in CUTS.size():
		screen.queue.then(_show_cut.bind(ii))
		screen.queue.play(cuts[ii], [CUTS[ii][1]])
	screen.queue.then(_return_from_cuts)
	screen.queue.together([[readers[READER_AFTER_CUTS], ["Movie2"]]], [[near_talker, RrkAssets.P1_ENTRANCE_MAT_BACK_SOUND]])
	screen.queue.then(_after_return)

func arrive_from_site() -> void:
	show_mattie(MATTIE_WALKER)
	screen.queue.play(matties[MATTIE_WALKER], ["EnterD"])
	screen.queue.then(matties[MATTIE_WALKER].play_sequence.bind("Rest"))

func arrive_from_learn() -> void:
	var from_gateway = screen.arrival == RrkEntranceRules.Arrival.GATEWAY
	show_mattie(MATTIE_WALKER)
	matties[MATTIE_WALKER].play_sequence("Rest2" if from_gateway else "Rest")
	if from_gateway and screen.host_present:
		show_reader(READER_STANDING)

func stop_cast() -> void:
	near_talker.stop()
	far_talker.stop()
	for player in matties.values() + readers.values():
		if player.playing:
			player.show_cel(player.current_cel)
	show_mattie(MATTIE_WALKER)

func leave(exit: RrkEntranceRules.Exit) -> void:
	var from_gateway = screen.arrival == RrkEntranceRules.Arrival.GATEWAY
	var sequences = RrkEntranceRules.exit_sequences(screen.arrival, exit, screen.host_present)
	var chains: Array = [[matties[MATTIE_WALKER], sequences]]
	if exit == RrkEntranceRules.Exit.SKILL_SITE and from_gateway and screen.host_present:
		show_reader(READER_LEAVING)
		chains.append([readers[READER_LEAVING], ["Movie8"]])
	screen.queue.together(chains)

func click(spot_name: String) -> void:
	if spot_name == MATTIE_SPOT:
		click_mattie()
	elif spot_name == READER_SPOT:
		show_reader(READER_CLICKED)
		readers[READER_CLICKED].play_sequence("Movie6")

func click_mattie() -> void:
	if near_talker.active or far_talker.active:
		return
	var near = screen.arrival == RrkEntranceRules.Arrival.GATEWAY
	var talker = near_talker if near else far_talker
	var clip = RrkEntranceRules.mattie_click_clip(screen.arrival, screen.session().counter(screen.path))
	show_mattie(MATTIE_NEAR if near else MATTIE_FAR)
	talker.say(clip, _after_mattie.bind("Rest2" if near else "Rest"))

func idle(value: int) -> void:
	if value < RrkAssets.P1_ENTRANCE_IDLE_PROPS.size():
		screen.props.press(RrkAssets.P1_ENTRANCE_IDLE_PROPS[value])
	elif value == RrkAssets.P1_ENTRANCE_IDLE_PROPS.size():
		screen.props.shine_clock()
	elif value == RrkEntranceRules.IDLE_DRAWS - 1 and screen.host_present:
		if reader_number < 0 or not readers[reader_number].playing:
			show_reader(READER_STANDING)
			readers[READER_STANDING].play_sequence("Idle")
	else:
		click_mattie()

func on_sound_finished(finished_handle: int) -> void:
	near_talker.on_sound_finished(finished_handle)
	far_talker.on_sound_finished(finished_handle)

func show_mattie(number: int) -> void:
	mattie_number = number
	for other in matties:
		matties[other].visible = other == number

func show_reader(number: int) -> void:
	reader_number = number
	for other in readers:
		readers[other].visible = other == number
	var player: RrkAnimationPlayer = readers[number]
	var placement: Dictionary = player.sequences[READER_SHEETS[number][1]].placements[0]
	player.set_placed_position(Vector2i(int(placement.x), int(placement.y)))
	player.show_cel(int(placement.frame))

func hide_readers() -> void:
	reader_number = -1
	for player in readers.values():
		player.visible = false

func _hidden(sheet_key: String, layer: int) -> RrkAnimationPlayer:
	var player: RrkAnimationPlayer = screen.load_sheet(sheet_key, layer)
	player.visible = false
	return player

func _add_over_spot(spot_name: String, player: RrkAnimationPlayer) -> void:
	screen.hotspots.add_predicate(spot_name, Rect2i(Vector2i.ZERO, RrkAssets.NATIVE_SIZE), _is_over.bind(player))

func _is_over(point: Variant, player: RrkAnimationPlayer) -> bool:
	if not player.visible or player.current_cel < 0:
		return false
	return Rect2i(player.cel_origin, player.cel_regions[player.current_cel].size).has_point(point)

func _start_conversation() -> void:
	screen.session().mark_visited(VISITED_INDEX)
	show_mattie(MATTIE_CONVERSATION)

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
	screen.host_present = false
	show_mattie(MATTIE_NEAR)
	show_reader(READER_AFTER_CUTS)

func _after_return() -> void:
	hide_readers()
	_after_mattie("Rest2")
	screen.idle_count = 0

func _after_mattie(sequence_name: String) -> void:
	show_mattie(MATTIE_WALKER)
	matties[MATTIE_WALKER].play_sequence(sequence_name)

func _on_reader_finished(_sequence_name: String, number: int) -> void:
	if reader_number == number and not screen.leaving:
		show_reader(READER_STANDING)
