class_name RrfInsideTreehouse
extends RrfInsidePlace

const PLACE_NAME = "treehouse"
const OWL = "owl"
const RABBIT = "rabbit"
const OWL_REST_POSE = 2
const OWL_FIRST_VISIT_POSE = 0
const RABBIT_REST_POSE = 0

func _init() -> void:
	place = PLACE_NAME
	palette = RrfAssets.TREEHOUSE_PALETTE
	background = RrfAssets.TREEHOUSE_BACKGROUND
	table_name = RrfAssets.TABLE_TREEHOUSE
	characters = {
		OWL: {FIELD_SHEET: RrfAssets.TREEHOUSE_OWL_SHEET, FIELD_LAYER: RrfAssets.INSIDE_HOST_LAYER, FIELD_REST_POSE: OWL_REST_POSE, FIELD_FIRST_VISIT_POSE: OWL_FIRST_VISIT_POSE},
		RABBIT: {FIELD_SHEET: RrfAssets.TREEHOUSE_RABBIT_SHEET, FIELD_LAYER: RrfAssets.INSIDE_RABBIT_LAYER, FIELD_REST_POSE: RABBIT_REST_POSE, FIELD_FIRST_VISIT_POSE: RABBIT_REST_POSE},
	}
	rabbit_name = RABBIT
	regions = RrfAssets.TREEHOUSE_REGIONS
	activities = RrfAssets.TREEHOUSE_ACTIVITIES
	ambient_entries = RrfAssets.TREEHOUSE_AMBIENT
