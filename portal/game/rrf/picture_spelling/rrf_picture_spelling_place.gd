class_name RrfPictureSpellingPlace
extends RrfOutsidePlace

const PLACE_NAME = "treehouse"
const TALKER = "talker"
const RABBIT = "rabbit"
const SINGER = "singer"

func _init() -> void:
	place = PLACE_NAME
	screen_name = RrfAssets.PLACE_OUTSIDE_SCREENS[PLACE_NAME]
	inside_screen = PLACE_NAME
	palette = RrfAssets.PICTURE_SPELLING_PALETTE
	background = RrfAssets.PICTURE_SPELLING_BACKGROUND
	table_name = RrfAssets.TABLE_PICTURE_SPELLING
	speakers = {
		TALKER: {FIELD_KIND: KIND_ANIMATION, FIELD_SHEET: RrfAssets.PICTURE_SPELLING_TALKER_SHEET, FIELD_LAYER: RrfAssets.PICTURE_SPELLING_BOARD_LAYER},
		RABBIT: {FIELD_KIND: KIND_CHARACTER, FIELD_SHEET: RrfAssets.PICTURE_SPELLING_RABBIT_SHEET, FIELD_LAYER: RrfAssets.PICTURE_SPELLING_RABBIT_LAYER},
		SINGER: {FIELD_KIND: KIND_CHARACTER, FIELD_SHEET: RrfAssets.PICTURE_SPELLING_SINGER_SHEET, FIELD_LAYER: RrfAssets.PICTURE_SPELLING_SINGER_LAYER},
	}
	rabbit_name = RABBIT
	song_name = SINGER
	regions = RrfAssets.PICTURE_SPELLING_REGIONS
	exit_works_when_locked = true
	hides_rabbit_before_inside = true
	game_class = RrfPictureSpellingGame
