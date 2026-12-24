class_name RrfFeelingsPlace
extends RrfOutsidePlace

const PLACE_NAME = "studio"
const PIERRE = "pierre"
const RABBIT = "rabbit"
const RESTING_BIRDS = "resting_birds"
const SINGER = "singer"
const FIELD_MUSIC = "music"

func _init() -> void:
	place = PLACE_NAME
	screen_name = RrfAssets.PLACE_OUTSIDE_SCREENS[PLACE_NAME]
	inside_screen = PLACE_NAME
	palette = RrfAssets.FEELINGS_GREETING_PALETTE
	background = RrfAssets.FEELINGS_GREETING_BACKGROUND
	table_name = RrfAssets.TABLE_FEELINGS
	speakers = {
		PIERRE: {FIELD_KIND: KIND_CHARACTER, FIELD_SHEET: RrfAssets.FEELINGS_PIERRE_SHEET, FIELD_LAYER: RrfAssets.FEELINGS_PIERRE_LAYER, FIELD_REST_POSE: RrfAssets.FEELINGS_PIERRE_REST_POSE, FIELD_STARTS_HIDDEN: true},
		RABBIT: {FIELD_KIND: KIND_CHARACTER, FIELD_SHEET: RrfAssets.FEELINGS_RABBIT_SHEET, FIELD_LAYER: RrfAssets.FEELINGS_RABBIT_LAYER, FIELD_REST_POSE: RrfAssets.FEELINGS_RABBIT_REST_POSE, FIELD_STARTS_HIDDEN: true},
		RESTING_BIRDS: {FIELD_KIND: KIND_CHARACTER, FIELD_SHEET: RrfAssets.FEELINGS_RESTING_BIRDS_SHEET, FIELD_LAYER: RrfAssets.FEELINGS_RESTING_BIRDS_LAYER, FIELD_STARTS_HIDDEN: true, FIELD_BLINKS_WHILE_SPEAKING: true},
		SINGER: {FIELD_KIND: KIND_CHARACTER, FIELD_SHEET: RrfAssets.FEELINGS_SINGER_SHEET, FIELD_LAYER: RrfAssets.FEELINGS_SINGER_LAYER, FIELD_REST_PARTS: RrfAssets.FEELINGS_SINGER_REST_PARTS, FIELD_STARTS_HIDDEN: true},
	}
	rabbit_name = RABBIT
	song_name = SINGER
	regions = RrfAssets.FEELINGS_REGIONS
	has_farewell = true
	inside_by_movie = true
	press_acts_after_greeting = false
	game_class = RrfFeelingsGame

func pick_loop_sound(screen: RrfScreen) -> String:
	var music: Array = table(screen)[FIELD_MUSIC]
	return str(music[screen.pick(LOOP_SITE + place, music.size())])
