class_name RrkCountingLakeCut
extends RefCounted

const SONG_SEQUENCE = "MySongBook"
const START_SEQUENCE = "StartTalk"
const END_SEQUENCE = "EndTalk"
const LAYER = 20

var screen: RrkCampScreen = null
var active = false
var mouth: RrkAnimationPlayer = null
var spike: RrkAnimationPlayer = null

func _init(owner_screen: RrkCampScreen) -> void:
	screen = owner_screen

func steps() -> Array:
	var found = RrkBonusCut.new(screen).found_sequence()
	clear()
	mouth = _hidden(RrkAssets.COUNTING_LAKE_MOUTH)
	mouth.set_placed_position(RrkAssets.COUNTING_LAKE_MOUTH_POSITION)
	spike = _hidden(RrkAssets.CAMP_COMMON_SPIKE_SHEET)
	return [
		RrkCountingLakeTalker.call_step(_show_mouth),
		RrkCountingLakeTalker.play_step(mouth, SONG_SEQUENCE),
		RrkCountingLakeTalker.call_step(_show_spike),
		RrkCountingLakeTalker.play_step(spike, START_SEQUENCE),
		RrkCountingLakeTalker.play_step(spike, found),
		RrkCountingLakeTalker.play_step(spike, END_SEQUENCE),
		RrkCountingLakeTalker.call_step(clear),
	]

func clear() -> void:
	screen.free_player(mouth)
	screen.free_player(spike)
	mouth = null
	spike = null
	if active:
		active = false
		screen.uncover_scene()

func _hidden(sheet_key: String) -> RrkAnimationPlayer:
	var player = screen.load_sheet(sheet_key, LAYER)
	player.visible = false
	return player

func _show_mouth() -> void:
	active = true
	screen.cover_scene(RrkAssets.COUNTING_LAKE_CUT_BACKGROUND, RrkAssets.COUNTING_LAKE_CUT_BACKGROUND)
	mouth.visible = true

func _show_spike() -> void:
	mouth.visible = false
	screen.show_scene(RrkAssets.CAMP_COMMON_PALETTE, RrkAssets.CAMP_COMMON_BACKGROUND)
	spike.visible = true
