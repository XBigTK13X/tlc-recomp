extends Rr3Screen

const LEAVE_SPOT = "leave"

var leaves_game = false

func enter() -> void:
	show_scene(Rr3Assets.MAIN_MENU_PALETTE, Rr3Assets.MAIN_MENU_BACKGROUND)
	hotspots.add_rect(LEAVE_SPOT, FULL_SCREEN)
	hotspots.bind_key(KEY_ESCAPE, LEAVE_SPOT)

func on_hotspot(spot_name: String) -> void:
	if spot_name != LEAVE_SPOT:
		return
	if leaves_game:
		module.leave_game()
	else:
		module.show_main_menu()
