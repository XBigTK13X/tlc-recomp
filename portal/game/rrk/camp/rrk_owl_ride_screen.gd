class_name RrkOwlRideScreen
extends RrkCampScreen

const CAMPSITE_SCREEN = "campsite"

var path = 1
var ride: RrkAnimationPlayer = null
var stage_index = 0
var locked = true
var leaving = false

func enter() -> void:
	cursor_hidden = true
	locked = true
	hotspots.input_locked = true
	show_scene(RrkAssets.CAMP_OWL_PALETTES[0], RrkAssets.CAMP_OWL_BACKGROUNDS[0])
	ride = load_sheet(RrkAssets.CAMP_OWL, 1)
	ride.sequence_finished.connect(_on_sequence_finished)
	ride.play_sequence(RrkAssets.OWL_RIDE_START)

func exit() -> void:
	free_players()
	ride = null

func handle_back() -> void:
	pass

func campsite_mode() -> int:
	return RrkAssets.OWL_RIDE_CAMPSITE_OFFSET + path

func _on_sequence_finished(sequence_name: String) -> void:
	if sequence_name == RrkAssets.OWL_RIDE_START:
		stage_index = 1
		show_scene(RrkAssets.CAMP_OWL_PALETTES[1], RrkAssets.CAMP_OWL_BACKGROUNDS[1])
		ride.play_sequence(RrkAssets.OWL_RIDE_FINISH)
	elif sequence_name == RrkAssets.OWL_RIDE_FINISH and not leaving:
		stage_index = 2
		leaving = true
		module.replace_screen(CAMPSITE_SCREEN, campsite_mode())
