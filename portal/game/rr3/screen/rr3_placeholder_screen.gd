extends TlcShellScreen

const LEAVE_SPOT = "leave"

var module: Rr3Module = null

func enter() -> void:
	show_scene(Rr3Assets.MAIN_MENU_PALETTE, Rr3Assets.MAIN_MENU_BACKGROUND)
	hotspots.add_rect(LEAVE_SPOT, FULL_SCREEN)
	hotspots.bind_key(KEY_ESCAPE, LEAVE_SPOT)

func on_hotspot(spot_name: String) -> void:
	if spot_name == LEAVE_SPOT:
		module.leave_game()
