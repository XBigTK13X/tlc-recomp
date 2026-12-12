class_name TlcAnimationSheet
extends RefCounted

var key = ""
var track_count = 0
var cel_count = 0
var meta: Array = []
var tracks: Array = []
var cel_regions: Array[Rect2i] = []
var atlas_texture: Texture2D
var uses_absolute_coordinates = false
var persistent_cel_flags = 0

static func create(sheet_key: String, event_tracks: Array, regions: Array[Rect2i], texture: Texture2D) -> TlcAnimationSheet:
	var sheet = TlcAnimationSheet.new()
	sheet.key = sheet_key
	sheet.tracks = event_tracks
	sheet.track_count = event_tracks.size()
	sheet.cel_regions = regions
	sheet.cel_count = regions.size()
	sheet.atlas_texture = texture
	return sheet

static func from_pack_data(sheet_key: String, description: Dictionary, atlas_image: Image) -> TlcAnimationSheet:
	var event_tracks: Array = []
	for track_data in description.tracks:
		var track: Array[TlcAnimationEvent] = []
		for event_data in track_data:
			track.append(TlcAnimationEvent.from_dictionary(event_data))
		event_tracks.append(track)
	var regions: Array[Rect2i] = []
	for cel_data in description.cels:
		regions.append(Rect2i(int(cel_data.atlas_x), int(cel_data.atlas_y), int(cel_data.width), int(cel_data.height)))
	var sheet = create(sheet_key, event_tracks, regions, ImageTexture.create_from_image(atlas_image))
	sheet.track_count = int(description.track_count)
	sheet.cel_count = int(description.cel_count)
	sheet.meta = description.meta
	sheet.uses_absolute_coordinates = bool(description.uses_absolute_coordinates)
	sheet.persistent_cel_flags = int(description.get("persistent_cel_flags", 0))
	return sheet

func is_persistent(event: TlcAnimationEvent) -> bool:
	return event.flags & persistent_cel_flags != 0

func track(track_index: int) -> Array:
	return tracks[track_index]

func cel_size(cel_index: int) -> Vector2i:
	return cel_regions[cel_index].size
