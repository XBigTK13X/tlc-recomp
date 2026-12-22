class_name RrkDinerCutScreen
extends RrkCampScreen

const SITE_SCREEN = "skill_site"
const MOUTH_SEQUENCE = "DefSeq"
const SPIKE_PREFIX = "Found"
const SPIKE_PICTURES = [0, 1, 2, 3, 2, 4]

var path = 2
var mouth: RrkAnimationPlayer = null
var spike: RrkAnimationPlayer = null
var leaving = false

func enter() -> void:
	pool = module.host.use_sound_pool()
	hotspots.input_locked = true
	show_scene(RrkAssets.DINER_LINEUP_CUT_BACKGROUND, RrkAssets.DINER_LINEUP_CUT_BACKGROUND)
	mouth = load_sheet(RrkAssets.DINER_LINEUP_CUT_MOUTH, RrkAssets.DINER_LINEUP_CUT_LAYER)
	mouth.set_placed_position(RrkAssets.DINER_LINEUP_CUT_MOUTH_POSITION)
	mouth.sequence_finished.connect(_on_mouth_finished)
	mouth.play_sequence(MOUTH_SEQUENCE)

func exit() -> void:
	if pool != null:
		pool.stop_all()
	free_players()
	mouth = null
	spike = null

func handle_back() -> void:
	pass

func found_sequence() -> String:
	var owned = 0
	for path_number in range(1, RrkAssets.PATH_COUNT + 1):
		if session().bonus(path_number) > 0:
			owned += 1
	return SPIKE_PREFIX + str(SPIKE_PICTURES[clampi(owned, 1, SPIKE_PICTURES.size() - 1)])

func _on_mouth_finished(_sequence_name: String) -> void:
	mouth.visible = false
	show_scene(RrkAssets.CAMP_COMMON_PALETTE, RrkAssets.CAMP_COMMON_BACKGROUND)
	spike = load_sheet(RrkAssets.CAMP_COMMON_SPIKE_SHEET, RrkAssets.DINER_LINEUP_CUT_LAYER)
	spike.sequence_finished.connect(_on_spike_finished)
	spike.play_sequence(found_sequence())

func _on_spike_finished(_sequence_name: String) -> void:
	if leaving:
		return
	leaving = true
	module.replace_screen(SITE_SCREEN, path)
