class_name RrfTrack
extends RefCounted

const HIDDEN_FRAME = -1
const HIDDEN_MARKERS = [254, 255]
const FRAME_MILLISECONDS = 100

var is_character_track = false
var frame_count = 0
var _poses: PackedInt32Array = []
var _parts: Array[PackedInt32Array] = []
var _frames: PackedInt32Array = []

static func from_data(track_data: Dictionary) -> RrfTrack:
	if track_data.has("parts"):
		return for_character(track_data.poses, track_data.parts)
	return for_sheet(track_data.frames)

static func for_character(poses: Array, parts: Array) -> RrfTrack:
	var track = RrfTrack.new()
	track.is_character_track = true
	track._poses = PackedInt32Array(poses)
	for part in parts:
		track._parts.append(PackedInt32Array(part))
		track.frame_count = maxi(track.frame_count, part.size())
	return track

static func for_sheet(frames: Array) -> RrfTrack:
	var track = RrfTrack.new()
	track._frames = PackedInt32Array(frames)
	track.frame_count = frames.size()
	return track

func pose_at(frame_index: int) -> int:
	return _shown_value(_poses, frame_index)

func part_frame_at(part_index: int, frame_index: int) -> int:
	return _shown_value(_parts[part_index], frame_index) if part_index < _parts.size() else HIDDEN_FRAME

func sheet_frame_at(frame_index: int) -> int:
	return _frames[frame_index] if frame_index >= 0 and frame_index < _frames.size() else 0

static func _shown_value(values: PackedInt32Array, frame_index: int) -> int:
	if frame_index < 0 or frame_index >= values.size() or values[frame_index] in HIDDEN_MARKERS:
		return HIDDEN_FRAME
	return values[frame_index]
