class_name RrfPlaceholderScreen
extends RrfScreen

const LEAVE_SPOT = "leave"

var screen_name = ""
var is_overlay = false

func enter() -> void:
	if is_overlay:
		freezes_screens_below = true
	else:
		show_scene(RrfAssets.PLACEHOLDER_PALETTE, RrfAssets.PLACEHOLDER_BACKGROUND)
	hotspots.add_rect(LEAVE_SPOT, full_screen())
	hotspots.bind_key(KEY_ESCAPE, LEAVE_SPOT)

func on_hotspot(spot_name: String) -> void:
	if spot_name != LEAVE_SPOT:
		return
	if not is_overlay:
		module.follow_back(screen_name)
	else:
		module.close_overlay()
