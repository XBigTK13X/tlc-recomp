extends Rr1Screen

const SCENES = {
	"match": [Rr1Assets.MATCH_PALETTE, Rr1Assets.MATCH_BACKGROUND],
	"sort": [Rr1Assets.SORT_PALETTE, Rr1Assets.SORT_BACKGROUND],
	"label": [Rr1Assets.LABEL_PALETTE, Rr1Assets.LABEL_BACKGROUND],
	"train": [Rr1Assets.TRAIN_PALETTE, Rr1Assets.TRAIN_BACKGROUND],
}
const MAT_HOTSPOTS = {
	"match": Rect2i(403, 20, 72, 102),
	"label": Rect2i(429, 42, 72, 102),
}
const MAT_SPOT = "mat"

var activity = ""

func enter() -> void:
	var scene: Array = SCENES[activity]
	show_scene(scene[0], scene[1])
	if MAT_HOTSPOTS.has(activity):
		hotspots.add_rect(MAT_SPOT, MAT_HOTSPOTS[activity])

func control_panel_context() -> String:
	return activity

func on_hotspot(spot_name: String) -> void:
	if spot_name == MAT_SPOT:
		stop_sound()
		module.open_control_panel(activity)

func on_key(keycode: Key) -> void:
	if keycode == KEY_ESCAPE:
		module.show_station_hub()
