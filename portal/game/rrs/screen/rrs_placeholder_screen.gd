class_name RrsPlaceholderScreen
extends RrsScreen

const LEAVE_SPOT = "leave"
const QUIET_SCREEN = "transition"
const JOURNAL_ROOM_OFFSET = 1

var screen_name = ""
var argument = 0
var is_overlay = false

func enter() -> void:
	freezes_screens_below = is_overlay
	if not is_overlay:
		show_scene(RrsAssets.PLACEHOLDER_PALETTE, RrsAssets.PLACEHOLDER_BACKGROUND)
	hotspots.add_rect(LEAVE_SPOT, full_screen())
	if screen_name != QUIET_SCREEN:
		hotspots.bind_key(KEY_ESCAPE, LEAVE_SPOT)

func allows_bezel() -> bool:
	return not is_overlay and RrsModule.BEZEL_SCREENS.has(screen_name) and session().has_active()

func allows_options() -> bool:
	return not is_overlay and not RrsModule.NO_OPTIONS_SCREENS.has(screen_name) and session().has_active()

func allows_quit_question() -> bool:
	return not is_overlay and screen_name != QUIET_SCREEN and session().has_active()

func handle_back() -> void:
	if screen_name != QUIET_SCREEN:
		super()

func on_hotspot(spot_name: String) -> void:
	if spot_name != LEAVE_SPOT:
		return
	if screen_name == RrsProgress.ENTRY_SKILLWAY and session().has_active():
		module.replace_screen(RrsModule.SKILLWAY_SCREEN)
	elif screen_name == RrsProgress.ENTRY_RUNWAY and session().has_active():
		module.replace_screen(RrsModule.RUNWAY_SCREEN)
	elif screen_name == RrsProgress.ENTRY_ACTIVITY_ROOM and _science_is_open():
		module.replace_screen(RrsModule.SCIENCE_SCREEN)
	elif screen_name == RrsProgress.ENTRY_ACTIVITY_ROOM and _journal_is_open():
		module.replace_screen(RrsModule.JOURNAL_SCREEN)
	else:
		module.go_back()

func _journal_is_open() -> bool:
	return session().has_active() and int(session().record().activity) % RrsJournalRules.ACTIVITIES_PER_LEVEL == JOURNAL_ROOM_OFFSET

func _science_is_open() -> bool:
	if not session().has_active():
		return false
	var record = session().record()
	return int(record.activity) % 2 == 0 and int(record.finished) == RrsProgress.NOT_FINISHED
