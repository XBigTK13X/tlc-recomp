class_name Rr2MainMenuRules
extends RefCounted

enum EntryMode { TOUR, GREETING, SILENT }

const KEEP = -1
const NO_SIGN = -1
const GREETING_RABBIT_TRACK = 5
const ACTIVITY_KEYS = [KEY_1, KEY_2, KEY_3, KEY_4]
const TOUR_STEPS = [
	{"line": Rr2Assets.MAIN_MENU_TOUR_SPEECH[0], "pause": 0, "rabbit": 1, "mouse": 0, "sign": NO_SIGN},
	{"line": Rr2Assets.MAIN_MENU_TOUR_SPEECH[1], "pause": 0, "rabbit": 0, "mouse": 1, "sign": NO_SIGN},
	{"line": Rr2Assets.MAIN_MENU_TOUR_SPEECH[2], "pause": 0, "rabbit": 2, "mouse": KEEP, "sign": NO_SIGN},
	{"line": Rr2Assets.MAIN_MENU_TOUR_SPEECH[3], "pause": 500, "rabbit": 7, "mouse": KEEP, "sign": 0},
	{"line": Rr2Assets.MAIN_MENU_TOUR_SPEECH[4], "pause": 0, "rabbit": 4, "mouse": KEEP, "sign": 1},
	{"line": Rr2Assets.MAIN_MENU_TOUR_SPEECH[5], "pause": 500, "rabbit": 3, "mouse": KEEP, "sign": 2},
	{"line": Rr2Assets.MAIN_MENU_TOUR_SPEECH[6], "pause": 0, "rabbit": 8, "mouse": KEEP, "sign": 3},
	{"line": Rr2Assets.MAIN_MENU_TOUR_SPEECH[7], "pause": 400, "rabbit": 6, "mouse": KEEP, "sign": NO_SIGN},
	{"line": Rr2Assets.MAIN_MENU_TOUR_SPEECH[8], "pause": 0, "rabbit": 0, "mouse": 2, "sign": NO_SIGN},
	{"line": Rr2Assets.MAIN_MENU_TOUR_SPEECH[9], "pause": 0, "rabbit": 0, "mouse": KEEP, "sign": NO_SIGN},
	{"line": Rr2Assets.MAIN_MENU_TOUR_SPEECH[10], "pause": 0, "rabbit": 0, "mouse": KEEP, "sign": NO_SIGN},
]
const HELP_STEPS = [
	{"line": Rr2Assets.MAIN_MENU_HELP_SPEECH[0], "pause": 0, "rabbit": KEEP, "mouse": 3, "sign": NO_SIGN},
	{"line": Rr2Assets.MAIN_MENU_HELP_SPEECH[1], "pause": 0, "rabbit": KEEP, "mouse": 3, "sign": NO_SIGN},
	{"line": Rr2Assets.MAIN_MENU_HELP_SPEECH[2], "pause": 0, "rabbit": KEEP, "mouse": 4, "sign": NO_SIGN},
	{"line": Rr2Assets.MAIN_MENU_HELP_SPEECH[3], "pause": 0, "rabbit": KEEP, "mouse": 5, "sign": NO_SIGN},
]

static func entry_mode(tour_heard: bool, visited: bool) -> EntryMode:
	if not tour_heard:
		return EntryMode.TOUR
	return EntryMode.GREETING if visited else EntryMode.SILENT

static func activity_for_spot(spot_name: String) -> String:
	return spot_name if Rr2Session.ACTIVITIES.has(spot_name) else ""
