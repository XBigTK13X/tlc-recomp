class_name RrkSignInReplayScreen
extends RrkSignInDialogScreen

const CAMPSITE_SCREEN = "campsite"
const CLOSING_SCREEN = "closing"
const CAMPSITE_RETURN_MODE = 12

func _init() -> void:
	panel_sheet = RrkAssets.SIGN_IN_REPLAY
	first_rect = RrkAssets.SIGN_IN_REPLAY_AGAIN_RECT
	second_rect = RrkAssets.SIGN_IN_REPLAY_PARTY_RECT

func choose_first() -> void:
	module.session.reset_for_replay()
	module.session.save()
	module.replace_screen(CAMPSITE_SCREEN, CAMPSITE_RETURN_MODE)

func choose_second() -> void:
	module.replace_screen(CLOSING_SCREEN, 0)
