class_name RrkGetYourBearingsCut
extends RrkBonusCut

func _init(owner_screen: RrkCampScreen) -> void:
	super(owner_screen)
	background = RrkAssets.GET_YOUR_BEARINGS_CUT_BACKGROUND
	mouth_key = RrkAssets.GET_YOUR_BEARINGS_MOUTH
	eyes_key = RrkAssets.GET_YOUR_BEARINGS_EYES
	layer = RrkAssets.GET_YOUR_BEARINGS_OWL_LAYER
