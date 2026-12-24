class_name RrfAnimalMapPlace
extends RrfOutsidePlace

const PLACE_NAME = "workshop"
const BABS = "babs"
const RABBIT = "rabbit"
const SINGER = "singer"
const FIELD_MUSIC = "music"
const FIELD_USUAL = "usual"
const FIELD_CHOICES = "choices"
const MUSIC_SITE = "animal_map_music"
const MUSIC_CHOICE_SITE = "animal_map_music_choice"
const USUAL_ODDS = 2

func _init() -> void:
	place = PLACE_NAME
	screen_name = RrfAssets.PLACE_OUTSIDE_SCREENS[PLACE_NAME]
	inside_screen = PLACE_NAME
	palette = RrfAssets.ANIMAL_MAP_PALETTE
	background = RrfAssets.ANIMAL_MAP_BACKGROUND
	table_name = RrfAssets.TABLE_ANIMAL_MAP
	speakers = {
		BABS: {FIELD_KIND: KIND_CHARACTER, FIELD_SHEET: RrfAssets.ANIMAL_MAP_BABS_SHEET, FIELD_LAYER: RrfAssets.ANIMAL_MAP_BABS_LAYER, FIELD_REST_PARTS: RrfAssets.ANIMAL_MAP_BABS_REST_PARTS},
		RABBIT: {FIELD_KIND: KIND_CHARACTER, FIELD_SHEET: RrfAssets.ANIMAL_MAP_RABBIT_SHEET, FIELD_LAYER: RrfAssets.ANIMAL_MAP_RABBIT_LAYER, FIELD_STARTS_HIDDEN: true},
		SINGER: {FIELD_KIND: KIND_CHARACTER, FIELD_SHEET: RrfAssets.ANIMAL_MAP_SINGER_SHEET, FIELD_LAYER: RrfAssets.ANIMAL_MAP_SINGER_LAYER, FIELD_REST_PARTS: RrfAssets.ANIMAL_MAP_SINGER_REST_PARTS},
	}
	rabbit_name = RABBIT
	song_name = SINGER
	regions = RrfAssets.ANIMAL_MAP_REGIONS
	has_farewell = true
	game_class = RrfAnimalMapGame

func pick_loop_sound(screen: RrfScreen) -> String:
	var music: Dictionary = table(screen)[FIELD_MUSIC]
	if screen.pick(MUSIC_SITE, USUAL_ODDS) != 0:
		return str(music[FIELD_USUAL])
	var choices: Array = music[FIELD_CHOICES]
	return str(choices[screen.pick(MUSIC_CHOICE_SITE, choices.size())])
