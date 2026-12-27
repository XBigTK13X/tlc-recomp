class_name RrkLevelSetScreen
extends RrkCampScreen

const CATCH_SPOT = "catch"
const DONE_SPOT = "done"
const LEVEL_PREFIX = "level_"
const SELECTED_CEL = 1
const NORMAL_CEL = 0

var path = 1
var level = 1
var arrow: RrkAnimationPlayer = null
var buttons: Array = []
var done_button: RrkAnimationPlayer = null
var clip_handles: Array = []

static func level_spot(level_number: int) -> String:
	return LEVEL_PREFIX + str(level_number)

func enter() -> void:
	pool = module.host.use_sound_pool()
	pool.finished.connect(_on_sound_finished)
	level = module.session.practice_level(path)
	_build_art()
	hotspots.add_rect(CATCH_SPOT, full_screen())
	spot_cursors[CATCH_SPOT] = RrkAssets.CURSOR_ARROW
	for ii in buttons.size():
		var button: RrkAnimationPlayer = buttons[ii]
		hotspots.add_rect(level_spot(ii + 1), Rect2i(button.placed_position(), button.cel_regions[NORMAL_CEL].size))
	hotspots.add_rect(DONE_SPOT, Rect2i(done_button.placed_position(), done_button.cel_regions[0].size))
	hotspots.bind_key(KEY_ESCAPE, DONE_SPOT)
	place_arrow(level)
	clip_handles.append(play_clip(RrkAssets.CAMP_LEVEL_SET_SOUNDS[0]))

func exit() -> void:
	if pool != null and pool.finished.is_connected(_on_sound_finished):
		pool.finished.disconnect(_on_sound_finished)
	if pool != null:
		for handle in clip_handles:
			pool.stop(handle)
	clip_handles.clear()
	free_players()
	buttons.clear()
	arrow = null
	done_button = null

func on_hotspot(spot_name: String) -> void:
	if spot_name == DONE_SPOT:
		module.go_back()
	elif spot_name.begins_with(LEVEL_PREFIX):
		choose(int(spot_name.trim_prefix(LEVEL_PREFIX)))

func choose(level_number: int) -> bool:
	if level_number < 1 or level_number > RrkProgress.LEVEL_COUNT:
		return false
	if not module.session.set_practice_level(path, level_number):
		return false
	level = level_number
	place_arrow(level)
	return true

func place_arrow(level_number: int) -> void:
	var placement = arrow.sequences[RrkAssets.SEQUENCE_LEVEL_POSITIONS[level_number - 1]].placements[0]
	arrow.set_placed_position(Vector2i(int(placement.x), int(placement.y)))
	for ii in buttons.size():
		buttons[ii].show_cel(SELECTED_CEL if ii + 1 == level_number else NORMAL_CEL)

func arrow_position() -> Vector2i:
	return arrow.placed_position()

func _build_art() -> void:
	var sheets = RrkAssets.CAMP_LEVEL_SET_SHEETS
	load_sheet(sheets[RrkAssets.LEVEL_SET_PANEL], RrkAssets.LEVEL_SET_PANEL_LAYER)
	load_sheet(sheets[RrkAssets.LEVEL_SET_TITLE], RrkAssets.LEVEL_SET_DECOR_LAYER)
	load_sheet(sheets[RrkAssets.LEVEL_SET_LINE], RrkAssets.LEVEL_SET_DECOR_LAYER)
	arrow = load_sheet(sheets[RrkAssets.LEVEL_SET_ARROW], RrkAssets.LEVEL_SET_ARROW_LAYER)
	for sheet_index in RrkAssets.LEVEL_SET_BUTTONS:
		buttons.append(load_sheet(sheets[sheet_index], RrkAssets.LEVEL_SET_BUTTON_LAYER))
	done_button = load_sheet(sheets[RrkAssets.LEVEL_SET_DONE], RrkAssets.LEVEL_SET_BUTTON_LAYER)

func _on_sound_finished(handle: int, _key: String) -> void:
	if clip_handles.size() == 1 and handle == clip_handles[0]:
		clip_handles.append(play_clip(RrkAssets.CAMP_LEVEL_SET_SOUNDS[1]))
