class_name RrkNumberLumberCut
extends RrkBonusCut

func _init(owner_screen: RrkCampScreen) -> void:
	super(owner_screen)
	background = RrkAssets.NUMBER_LUMBER_CUT_BACKGROUND
	mouth_key = RrkAssets.NUMBER_LUMBER_MOUTH
	eyes_key = RrkAssets.NUMBER_LUMBER_EYES
	mouth_position = RrkAssets.NUMBER_LUMBER_MOUTH_POSITION
	eyes_position = RrkAssets.NUMBER_LUMBER_EYES_POSITION
	layer = RrkAssets.NUMBER_LUMBER_OWL_LAYER
