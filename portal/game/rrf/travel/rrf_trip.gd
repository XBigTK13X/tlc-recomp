class_name RrfTrip
extends RefCounted

enum Kind { OUTBOUND, INSIDE, HOMEWARD }

const HUB_SCREEN = "hub"
const FIELD_PLACE = "place"
const FIELD_OUTBOUND_MOVIE = "outbound_movie"
const FIELD_OUTBOUND_MUSIC = "outbound_music"
const FIELD_RETURN_MOVIE_FIRST_SCREEN = "return_movie_first_screen"
const FIELD_RETURN_MOVIE_INSIDE = "return_movie_inside"
const FIELD_RETURN_MUSIC = "return_music"
const FIELD_DRAWING_SLOT = "drawing_slot"
const FIELD_DRAWING_POSITION = "drawing_position"
const FIELD_MOVIE = "movie"
const FIELD_MUSIC = "music"

var kind = Kind.OUTBOUND
var place = ""
var movie = ""
var music = ""
var drawing_slot = 0
var drawing_position = Vector2i.ZERO
var destination = ""
var origin = ""

static func outbound(travel_table: Dictionary, place_name: String) -> RrfTrip:
	var data = _place_data(travel_table, place_name)
	if data.is_empty():
		return null
	var trip = _create(Kind.OUTBOUND, data)
	trip.movie = data[FIELD_OUTBOUND_MOVIE]
	trip.music = data[FIELD_OUTBOUND_MUSIC]
	trip.origin = HUB_SCREEN
	trip.destination = RrfAssets.PLACE_OUTSIDE_SCREENS[place_name]
	return trip

static func inside(travel_table: Dictionary, place_name: String) -> RrfTrip:
	var inside_data: Dictionary = travel_table[RrfAssets.TRAVEL_FIELD_INSIDE_TRIP]
	var data = _place_data(travel_table, place_name)
	if data.is_empty() or inside_data[FIELD_PLACE] != place_name:
		return null
	var trip = _create(Kind.INSIDE, data)
	trip.movie = inside_data[FIELD_MOVIE]
	trip.music = inside_data[FIELD_MUSIC]
	trip.drawing_slot = int(inside_data[FIELD_DRAWING_SLOT])
	trip.origin = RrfAssets.PLACE_OUTSIDE_SCREENS[place_name]
	trip.destination = place_name
	return trip

static func homeward(travel_table: Dictionary, place_name: String, from_first_screen: bool) -> RrfTrip:
	var data = _place_data(travel_table, place_name)
	if data.is_empty():
		return null
	var trip = _create(Kind.HOMEWARD, data)
	trip.movie = data[FIELD_RETURN_MOVIE_FIRST_SCREEN if from_first_screen else FIELD_RETURN_MOVIE_INSIDE]
	trip.music = data[FIELD_RETURN_MUSIC]
	trip.origin = RrfAssets.PLACE_OUTSIDE_SCREENS[place_name] if from_first_screen else place_name
	trip.destination = HUB_SCREEN
	return trip

static func _create(trip_kind: Kind, data: Dictionary) -> RrfTrip:
	var trip = RrfTrip.new()
	trip.kind = trip_kind
	trip.place = data[FIELD_PLACE]
	trip.drawing_slot = int(data[FIELD_DRAWING_SLOT])
	var point: Array = data[FIELD_DRAWING_POSITION]
	trip.drawing_position = Vector2i(int(point[0]), int(point[1]))
	return trip

static func _place_data(travel_table: Dictionary, place_name: String) -> Dictionary:
	for data in travel_table[RrfAssets.TRAVEL_FIELD_PLACES]:
		if data[FIELD_PLACE] == place_name:
			return data
	return {}
