class_name RrfInsideStore
extends RrfInsidePlace

const PLACE_NAME = "store"
const CUB = "cub"
const PAPA_BEAR = "papa_bear"
const RABBIT = "rabbit"
const REST_POSE = 0

func _init() -> void:
	place = PLACE_NAME
	palette = RrfAssets.STORE_PALETTE
	background = RrfAssets.STORE_BACKGROUND
	table_name = RrfAssets.TABLE_STORE
	characters = {
		CUB: _character(RrfAssets.STORE_CUB_SHEET, RrfAssets.STORE_CUB_LAYER),
		PAPA_BEAR: _character(RrfAssets.STORE_PAPA_BEAR_SHEET, RrfAssets.INSIDE_HOST_LAYER),
		RABBIT: _character(RrfAssets.STORE_RABBIT_SHEET, RrfAssets.INSIDE_RABBIT_LAYER),
	}
	rabbit_name = RABBIT
	regions = RrfAssets.STORE_REGIONS
	activities = RrfAssets.STORE_ACTIVITIES
	ambient_entries = RrfAssets.STORE_AMBIENT
	clears_beside_on_input = true
	restarts_idle_after_greeting = true

func _character(sheet: String, layer: int) -> Dictionary:
	return {FIELD_SHEET: sheet, FIELD_LAYER: layer, FIELD_REST_POSE: REST_POSE, FIELD_FIRST_VISIT_POSE: REST_POSE}
