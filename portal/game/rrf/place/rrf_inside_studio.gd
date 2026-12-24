class_name RrfInsideStudio
extends RrfInsidePlace

const PLACE_NAME = "studio"
const PIERRE = "pierre"
const RABBIT = "rabbit"
const PIERRE_REST_POSE = 0
const RABBIT_REST_POSE = 1

func _init() -> void:
	place = PLACE_NAME
	palette = RrfAssets.STUDIO_PALETTE
	background = RrfAssets.STUDIO_BACKGROUND
	table_name = RrfAssets.TABLE_STUDIO
	characters = {
		PIERRE: {FIELD_SHEET: RrfAssets.STUDIO_PIERRE_SHEET, FIELD_LAYER: RrfAssets.INSIDE_HOST_LAYER, FIELD_REST_POSE: PIERRE_REST_POSE, FIELD_FIRST_VISIT_POSE: PIERRE_REST_POSE},
		RABBIT: {FIELD_SHEET: RrfAssets.STUDIO_RABBIT_SHEET, FIELD_LAYER: RrfAssets.INSIDE_RABBIT_LAYER, FIELD_REST_POSE: RABBIT_REST_POSE, FIELD_FIRST_VISIT_POSE: RABBIT_REST_POSE},
	}
	rabbit_name = RABBIT
	regions = RrfAssets.STUDIO_REGIONS
	activities = RrfAssets.STUDIO_ACTIVITIES
	ambient_entries = RrfAssets.STUDIO_AMBIENT
