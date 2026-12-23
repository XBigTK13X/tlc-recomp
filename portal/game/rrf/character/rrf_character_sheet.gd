class_name RrfCharacterSheet
extends RefCounted

const NO_POSE = -1
const HIDDEN_FRAME = -1
const EYES_PREFIX = "Eyes"
const TALKER_PREFIX = "Talker"
const EYES_REST_FRAME = 1
const FULL_TALKER_FRAME_COUNT = 10
const FULL_TALKER_REST_FRAME = 9

var animation: TlcAnimationSheet = null
var part_names: Array[String] = []
var part_layers: Array[int] = []
var pose_names: Array[String] = []
var _pose_parts: Array = []

static func from_pack(pack: TlcPack, key: String) -> RrfCharacterSheet:
	var cels = pack.sheet(key)
	var parsed = JSON.parse_string(pack.read_entry(TlcPack.resource_entry(TlcPack.KIND_SHEETS, key, ".json")).get_string_from_utf8())
	if cels == null or not parsed is Dictionary or not parsed.has("poses"):
		push_error("RrfCharacterSheet: character " + key + " is not in the pack")
		return null
	return create(cels, parsed.parts, parsed.poses)

static func create(cels: TlcAnimationSheet, parts: Array, poses: Array) -> RrfCharacterSheet:
	var character_sheet = RrfCharacterSheet.new()
	for part in parts:
		character_sheet.part_names.append(str(part.name))
		character_sheet.part_layers.append(int(part.layer))
	var tracks: Array = []
	for pose in poses:
		character_sheet.pose_names.append(str(pose.name))
		character_sheet._pose_parts.append(pose.parts)
		for rows in pose.parts:
			tracks.append(_events(rows))
	character_sheet.animation = TlcAnimationSheet.create(cels.key, tracks, cels.cel_regions, cels.atlas_texture)
	return character_sheet

func part_count() -> int:
	return part_names.size()

func track_index(pose: int, part_index: int) -> int:
	return pose * part_count() + part_index

func frame_count(pose: int, part_index: int) -> int:
	return _rows(pose, part_index).size()

func has_frame(pose: int, part_index: int, frame: int) -> bool:
	var rows = _rows(pose, part_index)
	return frame >= 0 and frame < rows.size() and rows[frame] != null

func is_eyes(part_index: int) -> bool:
	return part_names[part_index].begins_with(EYES_PREFIX)

func rest_frame(pose: int, part_index: int) -> int:
	var count = frame_count(pose, part_index)
	if is_eyes(part_index):
		return EYES_REST_FRAME if count > 1 else HIDDEN_FRAME
	if part_names[part_index].begins_with(TALKER_PREFIX) and count == FULL_TALKER_FRAME_COUNT:
		return FULL_TALKER_REST_FRAME
	return 0

func _rows(pose: int, part_index: int) -> Array:
	if pose < 0 or pose >= _pose_parts.size() or _pose_parts[pose][part_index] == null:
		return []
	return _pose_parts[pose][part_index]

static func _events(rows: Variant) -> Array[TlcAnimationEvent]:
	var events: Array[TlcAnimationEvent] = []
	if rows != null:
		for row in rows:
			if row == null:
				events.append(TlcAnimationEvent.create(0, 0, TlcActor.AnimationCode.YIELD_TICK, 0))
			else:
				events.append(TlcAnimationEvent.create(int(row[1]), int(row[2]), int(row[0]), 0))
	events.append(TlcAnimationEvent.create(0, 0, TlcActor.AnimationCode.END, 0))
	return events
