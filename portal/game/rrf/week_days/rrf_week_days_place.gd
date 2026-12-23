class_name RrfWeekDaysPlace
extends RrfOutsidePlace

const PLACE_NAME = "store"
const TURTLE = "turtle"
const RABBIT = "rabbit"
const SINGER = "singer"

func _init() -> void:
	place = PLACE_NAME
	screen_name = RrfAssets.PLACE_OUTSIDE_SCREENS[PLACE_NAME]
	inside_screen = PLACE_NAME
	palette = RrfAssets.WEEK_DAYS_PALETTE
	background = RrfAssets.WEEK_DAYS_BACKGROUND
	table_name = RrfAssets.TABLE_WEEK_DAYS
	speakers = {
		TURTLE: {FIELD_KIND: KIND_CHARACTER, FIELD_SHEET: RrfAssets.WEEK_DAYS_TURTLE_SHEET, FIELD_LAYER: RrfAssets.WEEK_DAYS_TURTLE_LAYER},
		RABBIT: {FIELD_KIND: KIND_CHARACTER, FIELD_SHEET: RrfAssets.WEEK_DAYS_RABBIT_SHEET, FIELD_LAYER: RrfAssets.WEEK_DAYS_RABBIT_LAYER, FIELD_STARTS_HIDDEN: true},
		SINGER: {FIELD_KIND: KIND_CHARACTER, FIELD_SHEET: RrfAssets.WEEK_DAYS_SINGER_SHEET, FIELD_LAYER: RrfAssets.WEEK_DAYS_SINGER_LAYER, FIELD_REST_PARTS: RrfAssets.WEEK_DAYS_SINGER_REST_PARTS},
	}
	rabbit_name = RABBIT
	song_name = SINGER
	loop_sounds = [RrfAssets.WEEK_DAYS_LOOP_SOUND]
	regions = RrfAssets.WEEK_DAYS_REGIONS
	has_farewell = true
	hides_rabbit_before_inside = true
	game_class = RrfWeekDaysGame
