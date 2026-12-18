class_name RrkPlaceholderScreen
extends RrkScreen

const LEAVE_SPOT = "leave"

var screen_name = ""
var path = 0
var is_overlay = false

func enter() -> void:
	allows_pop = not is_overlay and RrkPopRules.ESTABLISHED_SCREENS.has(screen_name)
	if not is_overlay:
		show_scene(RrkAssets.PLACEHOLDER_PALETTE, RrkAssets.PLACEHOLDER_BACKGROUND)
	hotspots.add_rect(LEAVE_SPOT, full_screen())
	hotspots.bind_key(KEY_ESCAPE, LEAVE_SPOT)

func on_hotspot(spot_name: String) -> void:
	if spot_name == LEAVE_SPOT:
		module.go_back()
