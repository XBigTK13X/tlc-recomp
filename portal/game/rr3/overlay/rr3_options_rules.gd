class_name Rr3OptionsRules
extends RefCounted

const SIGN_IN = "sign_in"
const MAIN_MENU = "main_menu"
const SOUND = "sound"
const VOICE = "voice"
const CHALLENGE_LEVELS = "challenge_levels"
const CHALLENGE_LEVEL = "challenge_level"
const HELP = "help"
const RETURN_TO_MENU = "return_to_menu"
const NEW_PLAYER = "new_player"
const SAVE_EXIT = "save_exit"
const SAVE_NEWSPAPER = "save_newspaper"

static func commands_for(screen_name: String) -> Array:
	if screen_name == SIGN_IN:
		return [SOUND, VOICE, HELP, SAVE_EXIT]
	if screen_name == MAIN_MENU:
		return [SOUND, VOICE, CHALLENGE_LEVELS, HELP, NEW_PLAYER, SAVE_EXIT]
	if screen_name == Rr3MainMenuRules.PRINTING_PRESS:
		return [SOUND, VOICE, HELP, SAVE_NEWSPAPER, RETURN_TO_MENU, NEW_PLAYER, SAVE_EXIT]
	if Rr3Session.ACTIVITIES.has(screen_name):
		return [SOUND, VOICE, CHALLENGE_LEVEL, HELP, RETURN_TO_MENU, NEW_PLAYER, SAVE_EXIT]
	return []

static func topics_for(screen_name: String) -> Array:
	if screen_name == SIGN_IN:
		return Rr3Assets.HELP_TOPICS_SIGN_IN
	if screen_name == MAIN_MENU:
		return Rr3Assets.HELP_TOPICS_MAIN_MENU
	if screen_name == Rr3MainMenuRules.PRINTING_PRESS:
		return Rr3Assets.HELP_TOPICS_PRINTING_PRESS
	var index = Rr3Session.ACTIVITIES.find(screen_name)
	return Rr3Assets.HELP_TOPICS_ACTIVITIES[index] if index >= 0 else []

static func apply_levels(session: Rr3Session, profile_name: String, chosen: Dictionary) -> Array:
	var changed: Array = []
	for activity in chosen:
		var previous = session.level(profile_name, activity)
		if session.set_level(profile_name, activity, chosen[activity]) != previous:
			session.set_round_count(profile_name, activity, 0)
			changed.append(activity)
	return changed

static func restart_needed(screen_name: String, changed: Array) -> bool:
	return changed.has(screen_name)
