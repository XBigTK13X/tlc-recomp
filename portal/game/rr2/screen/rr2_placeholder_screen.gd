extends TlcScreen

const LEAVE_SPOT = "leave"
const FULL_SCREEN = Rect2i(Vector2i.ZERO, TlcGameModule.DEFAULT_NATIVE_SIZE)

var activity = ""
var on_leave = Callable()
var help_request_count = 0
var level_restart_count = 0

func enter() -> void:
	stage.set_palette(Rr2Assets.MAIN_MENU_PALETTE)
	stage.set_background(Rr2Assets.MAIN_MENU_BACKGROUND)
	hotspots.add_rect(LEAVE_SPOT, FULL_SCREEN)
	hotspots.bind_key(KEY_ESCAPE, LEAVE_SPOT)

func play_help() -> void:
	help_request_count += 1

func restart_at_level() -> void:
	level_restart_count += 1

func on_hotspot(spot_name: String) -> void:
	if spot_name == LEAVE_SPOT:
		on_leave.call()
