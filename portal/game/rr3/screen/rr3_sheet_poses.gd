class_name Rr3SheetPoses
extends RefCounted

static func layered(source: TlcAnimationSheet) -> TlcAnimationSheet:
	var tracks: Array = []
	for source_track in source.tracks:
		tracks.append(_layered_track(source, source_track))
	return _copy(source, tracks)

static func final_frame(source: TlcAnimationSheet, track_index: int = 0) -> TlcAnimationSheet:
	var track: Array = source.track(track_index)
	var group: Array = []
	var index = 0
	while index < track.size():
		var event: TlcAnimationEvent = track[index]
		var count = 1
		if event.code == TlcActor.AnimationCode.SET_COMPOSITE_COUNT:
			count = event.offset_x
			index += 1
		if index < track.size() and track[index].is_cel():
			group = track.slice(index, index + count)
			index += count
		else:
			index += 1
	if group.is_empty():
		return null
	var still: Array[TlcAnimationEvent] = []
	_add_group(still, group)
	still.append(TlcAnimationEvent.create(0, 0, TlcActor.AnimationCode.END, 0))
	return _copy(source, [still])

static func _layered_track(source: TlcAnimationSheet, source_track: Array) -> Array[TlcAnimationEvent]:
	var track: Array[TlcAnimationEvent] = []
	var kept: Array = []
	var index = 0
	while index < source_track.size():
		var event: TlcAnimationEvent = source_track[index]
		var count = 1
		if event.code == TlcActor.AnimationCode.SET_COMPOSITE_COUNT:
			count = event.offset_x
			index += 1
			event = source_track[index]
		if event.is_cel():
			var current: Array = source_track.slice(index, index + count)
			_add_group(track, kept + current)
			for placed in current:
				if source.is_persistent(placed) and not kept.any(func(other): return _same_place(other, placed)):
					kept.append(placed)
			index += current.size()
			continue
		if event.code == TlcActor.AnimationCode.YIELD_TICK and not kept.is_empty():
			_add_group(track, kept)
		else:
			track.append(event)
		index += 1
	return track

static func _add_group(track: Array[TlcAnimationEvent], cels: Array) -> void:
	track.append(TlcAnimationEvent.create(cels.size(), 0, TlcActor.AnimationCode.SET_COMPOSITE_COUNT, 0))
	track.append_array(cels)

static func _same_place(first: TlcAnimationEvent, second: TlcAnimationEvent) -> bool:
	return first.code == second.code and first.offset_x == second.offset_x and first.offset_y == second.offset_y

static func _copy(source: TlcAnimationSheet, tracks: Array) -> TlcAnimationSheet:
	var sheet = TlcAnimationSheet.create(source.key, tracks, source.cel_regions, source.atlas_texture)
	sheet.uses_absolute_coordinates = source.uses_absolute_coordinates
	sheet.persistent_cel_flags = 0
	return sheet
