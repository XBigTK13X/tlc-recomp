class_name Rr2PanelBook
extends RefCounted

enum OpenMode { PUSH, REPLACE }

const HUB_CONTEXT = "main_menu"
const PERCENT_SCALE = 100

static func is_hub(context: String) -> bool:
	return context == HUB_CONTEXT

static func activities(context: String) -> Array:
	return Rr2Session.ACTIVITIES if is_hub(context) else [context]

static func page_count(context: String) -> int:
	return activities(context).size()

static func can_go_back(page_index: int) -> bool:
	return page_index > 0

static func can_go_next(page_index: int, count: int) -> bool:
	return page_index < count - 1

static func main_page_buttons(context: String) -> Array:
	var travel_button = Rr2Assets.PANEL_SIGN_IN_BUTTON if is_hub(context) else Rr2Assets.PANEL_MAIN_MENU_BUTTON
	return [
		Rr2Assets.PANEL_HELP_BUTTON,
		Rr2Assets.PANEL_EDUCATION_BUTTON,
		Rr2Assets.PANEL_LEVELS_BUTTON,
		travel_button,
		Rr2Assets.PANEL_SCORE_BUTTON,
		Rr2Assets.PANEL_SPEECH_BUTTON,
		Rr2Assets.PANEL_SOUND_BUTTON,
		Rr2Assets.PANEL_EXIT_BUTTON,
	]

static func levels_open_mode(context: String) -> OpenMode:
	return OpenMode.PUSH if is_hub(context) else OpenMode.REPLACE

static func score_row(correct: int, tries: int) -> String:
	if tries <= 0:
		return ""
	return str(correct * PERCENT_SCALE / tries) + " %"
