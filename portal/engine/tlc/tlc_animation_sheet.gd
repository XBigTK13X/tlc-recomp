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
var frame_milliseconds = 0
var _atlas_image: Image = null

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
	sheet.frame_milliseconds = int(description.get("frame_milliseconds", 0))
	return sheet

func is_persistent(event: TlcAnimationEvent) -> bool:
	return event.flags & persistent_cel_flags != 0

func track(track_index: int) -> Array:
	return tracks[track_index]

func atlas_image() -> Image:
	if _atlas_image == null:
		_atlas_image = atlas_texture.get_image()
	return _atlas_image

func end_event_index(track_index: int) -> int:
	var events = track(track_index)
	for ii in events.size():
		if events[ii].code == TlcActor.AnimationCode.END:
			return ii
	return events.size() - 1

func frame_start(track_index: int, frame_index: int) -> int:
	var events = track(track_index)
	var start_index = 0
	var index = 0
	var frames_passed = 0
	var composite_count = 1
	while index < events.size() and frame_index >= 0:
		var event: TlcAnimationEvent = events[index]
		if event.code == TlcActor.AnimationCode.END:
			break
		if event.is_cel() or event.code == TlcActor.AnimationCode.YIELD_TICK:
			if frames_passed == frame_index:
				return start_index
			frames_passed += 1
			index += composite_count if event.is_cel() else 1
			composite_count = 1
			start_index = index
			continue
		if event.code == TlcActor.AnimationCode.SET_COMPOSITE_COUNT:
			composite_count = event.offset_x
		index += 1
	return -1

func frame_front_cel(track_index: int, frame_index: int) -> TlcAnimationEvent:
	var start_index = frame_start(track_index, frame_index)
	if start_index < 0:
		return null
	var events = track(track_index)
	var composite_count = 1
	for ii in range(start_index, events.size()):
		var event: TlcAnimationEvent = events[ii]
		if event.is_cel():
			return events[mini(ii + composite_count, events.size()) - 1]
		if event.code == TlcActor.AnimationCode.YIELD_TICK:
			break
		if event.code == TlcActor.AnimationCode.SET_COMPOSITE_COUNT:
			composite_count = event.offset_x
	return null

func cel_size(cel_index: int) -> Vector2i:
	return cel_regions[cel_index].size
