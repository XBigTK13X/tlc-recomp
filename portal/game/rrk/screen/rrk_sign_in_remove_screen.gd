class_name RrkSignInRemoveScreen
extends RrkSignInDialogScreen

func _init() -> void:
	panel_sheet = RrkAssets.SIGN_IN_REMOVE_DIALOG
	first_rect = RrkAssets.SIGN_IN_REMOVE_YES_RECT
	second_rect = RrkAssets.SIGN_IN_REMOVE_NO_RECT

func choose_first() -> void:
	var target = sign_in_screen()
	module.close_overlay(func():
		if target != null and is_instance_valid(target):
			target.remove_selected())
