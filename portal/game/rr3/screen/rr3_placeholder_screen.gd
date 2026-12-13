extends Rr3Screen

const LEAVE_SPOT = "leave"

var activity = ""

func enter() -> void:
	show_scene(Rr3Assets.MAIN_MENU_PALETTE, Rr3Assets.MAIN_MENU_BACKGROUND)
	hotspots.add_rect(LEAVE_SPOT, FULL_SCREEN)
	hotspots.bind_key(KEY_ESCAPE, LEAVE_SPOT)
	add_options_button(Rr3Assets.MAIN_MENU_PALETTE)

func options_screen_name() -> String:
	return activity

func on_hotspot(spot_name: String) -> void:
	if spot_name == OPTIONS_SPOT:
		module.open_options()
	elif spot_name == LEAVE_SPOT:
		module.show_main_menu()
