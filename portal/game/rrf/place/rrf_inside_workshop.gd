class_name RrfInsideWorkshop
extends RrfInsidePlace

const PLACE_NAME = "workshop"
const BABS = "babs"
const RABBIT = "rabbit"
const BABS_REST_POSE = 2
const BABS_FIRST_VISIT_POSE = 0
const RABBIT_REST_POSE = 0

func _init() -> void:
	place = PLACE_NAME
	palette = RrfAssets.WORKSHOP_PALETTE
	background = RrfAssets.WORKSHOP_BACKGROUND
	table_name = RrfAssets.TABLE_WORKSHOP
	characters = {
		BABS: {FIELD_SHEET: RrfAssets.WORKSHOP_BABS_SHEET, FIELD_LAYER: RrfAssets.INSIDE_HOST_LAYER, FIELD_REST_POSE: BABS_REST_POSE, FIELD_FIRST_VISIT_POSE: BABS_FIRST_VISIT_POSE},
		RABBIT: {FIELD_SHEET: RrfAssets.WORKSHOP_RABBIT_SHEET, FIELD_LAYER: RrfAssets.INSIDE_RABBIT_LAYER, FIELD_REST_POSE: RABBIT_REST_POSE, FIELD_FIRST_VISIT_POSE: RABBIT_REST_POSE},
	}
	rabbit_name = RABBIT
	regions = RrfAssets.WORKSHOP_REGIONS
	activities = RrfAssets.WORKSHOP_ACTIVITIES
	ambient_entries = RrfAssets.WORKSHOP_AMBIENT
